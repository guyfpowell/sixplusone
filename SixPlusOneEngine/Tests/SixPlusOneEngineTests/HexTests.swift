import Foundation
import Testing
@testable import SixPlusOneEngine

struct HexTests {
    typealias Rules = Hex
    let rules = Hex(hardTime: .milliseconds(30))

    private func cell(_ row: Int, _ column: Int) -> Int { Rules.cell(row: row, column: column) }

    /// A position drawn row by row from the top: x is black, o is white, . is empty.
    private func position(_ rows: [String], toMove: Side = .black) -> Rules.State {
        precondition(rows.count == 9 && rows.allSatisfy { $0.count == 9 })
        var black = Rules.Cells()
        var white = Rules.Cells()
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                if character == "x" { black = black.inserting(cell(row, column)) }
                if character == "o" { white = white.inserting(cell(row, column)) }
            }
        }
        return Rules.State(black: black, white: white, toMove: toMove)
    }

    private let empty = Array(repeating: ".........", count: 9)

    private func place(_ row: Int, _ column: Int) -> Rules.Move { .place(cell(row, column)) }

    private func play(_ moves: [Rules.Move], from start: Rules.State? = nil) -> Rules.State {
        var current = start ?? rules.initialState()
        for move in moves {
            #expect(rules.legalMoves(in: current).contains(move), "\(move) should be legal")
            current = rules.applying(move, to: current)
        }
        return current
    }

    private func randomGame(seed: UInt64) -> (state: Rules.State, plies: Int) {
        var generator = SeededGenerator(seed: seed)
        var state = rules.initialState()
        var plies = 0
        while rules.outcome(of: state) == .ongoing {
            let moves = rules.legalMoves(in: state)
            state = rules.applying(moves[generator.index(below: moves.count)], to: state)
            plies += 1
        }
        return (state, plies)
    }

    // MARK: - The board

    @Test func theBoardIsNineByNine() {
        #expect(Rules.size == 9)
        #expect(Rules.cellCount == 81)
        #expect(Rules.cell(row: 2, column: 3) == 21)
        #expect(Rules.row(of: 21) == 2)
        #expect(Rules.column(of: 21) == 3)
    }

    @Test func cellsTouchSixOthersInTheMiddleAndFewerAtTheEdges() {
        #expect(Set(Rules.neighbours(of: cell(4, 4))) ==
            [cell(4, 5), cell(3, 5), cell(3, 4), cell(4, 3), cell(5, 3), cell(5, 4)])
        // The acute corners touch two cells, the obtuse corners three.
        #expect(Rules.neighbours(of: cell(0, 0)).count == 2)
        #expect(Rules.neighbours(of: cell(8, 8)).count == 2)
        #expect(Rules.neighbours(of: cell(0, 8)).count == 3)
        #expect(Rules.neighbours(of: cell(8, 0)).count == 3)
        #expect(Set(Rules.neighbours(of: cell(0, 4))) == [cell(0, 5), cell(0, 3), cell(1, 3), cell(1, 4)])
    }

    @Test func touchingIsMutual() {
        for a in 0 ..< Rules.cellCount {
            for b in Rules.neighbours(of: a) {
                #expect(Rules.neighbours(of: b).contains(a))
            }
        }
        // Each of 208 pairs is counted from both ends: 72 along rows, 72 along columns, 64 across.
        let total = (0 ..< Rules.cellCount).reduce(0) { $0 + Rules.neighbours(of: $1).count }
        #expect(total == 2 * (2 * 9 * 8 + 8 * 8))
    }

    @Test func theEdgesBelongToTheirSides() {
        #expect(Rules.isOnEdge(cell(0, 3), of: .black))
        #expect(Rules.isOnEdge(cell(8, 3), of: .black))
        #expect(!Rules.isOnEdge(cell(3, 0), of: .black))
        #expect(Rules.isOnEdge(cell(3, 0), of: .white))
        #expect(Rules.isOnEdge(cell(3, 8), of: .white))
        #expect(!Rules.isOnEdge(cell(0, 3), of: .white))
    }

    @Test func mirroringSwapsRowAndColumn() {
        #expect(Rules.mirror(cell(1, 5)) == cell(5, 1))
        #expect(Rules.mirror(cell(4, 4)) == cell(4, 4))
        for c in 0 ..< Rules.cellCount {
            #expect(Rules.mirror(Rules.mirror(c)) == c)
            // The mirror keeps who touches whom.
            #expect(Set(Rules.neighbours(of: Rules.mirror(c))) == Set(Rules.neighbours(of: c).map(Rules.mirror)))
        }
    }

    @Test func cellSetsHoldAllEightyOneCells() {
        var cells = Rules.Cells()
        for c in [0, 1, 63, 64, 65, 80] { cells = cells.inserting(c) }
        #expect(cells.cells == [0, 1, 63, 64, 65, 80])
        #expect(cells.count == 6)
        #expect(cells.contains(64) && cells.contains(80) && !cells.contains(79))
        let fewer = cells.removing(64).removing(0)
        #expect(fewer.cells == [1, 63, 65, 80])
    }

    // MARK: - Play

    @Test func theGameStartsEmptyWithBlackToMove() {
        let state = rules.initialState()
        #expect(rules.sideToMove(in: state) == .black)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(state.black.count == 0 && state.white.count == 0)
        let moves = rules.legalMoves(in: state)
        #expect(moves.count == 81)
        #expect(Set(moves) == Set((0 ..< 81).map { Rules.Move.place($0) }))
        #expect(!moves.contains(.swap))
    }

    @Test func aStoneGoesOnAnEmptyCellAndPassesTheTurn() {
        let state = play([place(4, 4)])
        #expect(state.stone(at: cell(4, 4)) == .black)
        #expect(rules.sideToMove(in: state) == .white)
        #expect(state.last == cell(4, 4))
        let next = play([place(4, 4), place(0, 8)])
        #expect(next.stone(at: cell(0, 8)) == .white)
        #expect(rules.sideToMove(in: next) == .black)
        #expect(next.count(of: .black) == 1 && next.count(of: .white) == 1)
    }

    @Test func aStoneCannotGoOnAnOccupiedCell() {
        let state = play([place(4, 4), place(3, 3)])
        let moves = rules.legalMoves(in: state)
        #expect(!moves.contains(place(4, 4)))
        #expect(!moves.contains(place(3, 3)))
        #expect(moves.count == 79)
        #expect(!moves.contains(.swap))
    }

    @Test func everyEmptyCellIsOfferedOnceInAFixedOrder() {
        let state = play([place(4, 4), place(3, 3), place(5, 6)])
        let moves = rules.legalMoves(in: state)
        #expect(Set(moves).count == moves.count)
        #expect(moves.count == 78)
        #expect(moves == rules.legalMoves(in: state))
    }

    // MARK: - Winning

    @Test func blackWinsByJoiningTopAndBottom() {
        var rows = empty
        rows[0] = "....x...."
        for row in 0 ..< 9 { rows[row] = "....x...." }
        let state = position(rows, toMove: .white)
        #expect(rules.outcome(of: state) == .win(.black))
        #expect(rules.legalMoves(in: state).isEmpty)
    }

    @Test func whiteWinsByJoiningLeftAndRight() {
        var rows = empty
        rows[4] = "ooooooooo"
        let state = position(rows)
        #expect(rules.outcome(of: state) == .win(.white))
        #expect(rules.legalMoves(in: state).isEmpty)
    }

    @Test func aChainOnTheLongDiagonalIsUnbroken() {
        // Each cell touches the one below and to its left.
        var rows = empty
        for row in 0 ..< 9 {
            var line = Array(".........")
            line[8 - row] = "x"
            rows[row] = String(line)
        }
        #expect(rules.outcome(of: position(rows)) == .win(.black))

        // The same cells for white join the left and right.
        var white = empty
        for row in 0 ..< 9 {
            var line = Array(".........")
            line[8 - row] = "o"
            white[row] = String(line)
        }
        #expect(rules.outcome(of: position(white)) == .win(.white))
    }

    @Test func cellsThatOnlyTouchAtACornerDoNotJoin() {
        // Row r, column r: each touches the next only across a corner, which is not a join.
        var rows = empty
        for row in 0 ..< 9 {
            var line = Array(".........")
            line[row] = "x"
            rows[row] = String(line)
        }
        #expect(rules.outcome(of: position(rows)) == .ongoing)
    }

    @Test func aGapInTheChainIsNotAWin() {
        var rows = empty
        for row in 0 ..< 9 where row != 5 { rows[row] = "....x...." }
        let state = position(rows)
        #expect(rules.outcome(of: state) == .ongoing)
        // Filling the gap wins.
        let after = rules.applying(place(5, 4), to: position(rows, toMove: .black))
        #expect(rules.outcome(of: after) == .win(.black))
    }

    @Test func theMoveThatJoinsTheEdgesEndsTheGame() {
        var rows = empty
        for row in 0 ..< 9 where row != 8 { rows[row] = "....x...." }
        rows[8] = "o........"
        let state = position(rows, toMove: .black)
        #expect(rules.outcome(of: state) == .ongoing)
        let after = rules.applying(place(8, 4), to: state)
        #expect(rules.outcome(of: after) == .win(.black))
        #expect(rules.legalMoves(in: after).isEmpty)
    }

    @Test func aChainToOneEdgeOnlyIsNotAWin() {
        var rows = empty
        for row in 0 ..< 8 { rows[row] = "....x...." }
        #expect(rules.outcome(of: position(rows)) == .ongoing)
        // Joined top to bottom is black's job; a white row from the left edge falls short.
        var whiteRows = empty
        whiteRows[3] = "oooooooo."
        #expect(rules.outcome(of: position(whiteRows)) == .ongoing)
    }

    @Test func blackJoiningLeftAndRightDoesNotWin() {
        var rows = empty
        rows[4] = "xxxxxxxxx"
        #expect(rules.outcome(of: position(rows)) == .ongoing)
    }

    @Test func aGameCannotBeDrawnAndAlwaysHasOneWinner() {
        for seed in 1 ... 60 as ClosedRange<UInt64> {
            let (state, plies) = randomGame(seed: seed)
            guard case .win(let winner) = rules.outcome(of: state) else {
                Issue.record("seed \(seed) did not end in a win")
                continue
            }
            #expect(plies >= 17 && plies <= 81)
            #expect(Rules.connects(state.stones(of: winner), side: winner))
            #expect(!Rules.connects(state.stones(of: winner.opponent), side: winner.opponent))
            #expect(rules.legalMoves(in: state).isEmpty)
        }
    }

    @Test func aFullBoardAlwaysHasExactlyOneWinner() {
        // Fill the board at random without stopping when a side wins.
        for seed in 1 ... 40 as ClosedRange<UInt64> {
            var generator = SeededGenerator(seed: seed)
            var cells = Array(0 ..< 81)
            for index in stride(from: 80, to: 0, by: -1) { cells.swapAt(index, generator.index(below: index + 1)) }
            var black = Rules.Cells()
            var white = Rules.Cells()
            for (index, c) in cells.enumerated() {
                if index.isMultiple(of: 2) { black = black.inserting(c) } else { white = white.inserting(c) }
            }
            #expect(Rules.connects(black, side: .black) != Rules.connects(white, side: .white))
        }
    }

    // MARK: - The winning chain

    @Test func thereIsNoChainUntilSomeoneWins() {
        #expect(Rules.winningChain(in: rules.initialState()).isEmpty)
        #expect(Rules.winningChain(in: play([place(4, 4), place(3, 3)])).isEmpty)
    }

    @Test func theChainRunsFromEdgeToEdgeThroughNeighbours() {
        for seed in 1 ... 30 as ClosedRange<UInt64> {
            let (state, _) = randomGame(seed: seed)
            let winner = try! #require(state.winner)
            let chain = Rules.winningChain(in: state)
            #expect(chain.count >= 9)
            #expect(chain.allSatisfy { state.stone(at: $0) == winner })
            for (a, b) in zip(chain, chain.dropFirst()) {
                #expect(Rules.neighbours(of: a).contains(b))
            }
            let (first, last) = (chain.first!, chain.last!)
            if winner == .black {
                #expect(Rules.row(of: first) == 0 && Rules.row(of: last) == 8)
            } else {
                #expect(Rules.column(of: first) == 0 && Rules.column(of: last) == 8)
            }
        }
    }

    @Test func theChainLeavesOutStonesThatLeadNowhere() {
        var rows = empty
        for row in 0 ..< 9 { rows[row] = "....x...." }
        rows[2] = "...xxx..."
        rows[3] = "....xx..."
        let chain = Rules.winningChain(in: position(rows))
        #expect(chain.count == 9)
        #expect(chain == (0 ..< 9).map { cell($0, 4) })
    }

    // MARK: - The swap

    @Test func whiteIsOfferedTheSwapOnlyAfterBlacksFirstStone() {
        let start = rules.initialState()
        #expect(!Rules.offersSwap(in: start))
        let first = play([place(2, 3)])
        #expect(Rules.offersSwap(in: first))
        #expect(rules.legalMoves(in: first).contains(.swap))
        #expect(rules.legalMoves(in: first).count == 81)
    }

    @Test func theSwapIsOfferedOnceOnly() {
        // White plays on instead.
        let second = play([place(2, 3), place(6, 6)])
        #expect(!Rules.offersSwap(in: second))
        #expect(!rules.legalMoves(in: second).contains(.swap))
        let third = play([place(2, 3), place(6, 6), place(4, 4)])
        #expect(!Rules.offersSwap(in: third))
        // White swaps, and it is not offered back to black.
        let swapped = play([place(2, 3), .swap])
        #expect(!Rules.offersSwap(in: swapped))
        #expect(!rules.legalMoves(in: swapped).contains(.swap))
    }

    @Test func theSwapTurnsTheStoneWhiteAndMirrorsIt() {
        let swapped = play([place(2, 6), .swap])
        #expect(swapped.black.count == 0)
        #expect(swapped.white.cells == [cell(6, 2)])
        #expect(swapped.stone(at: cell(6, 2)) == .white)
        #expect(swapped.stone(at: cell(2, 6)) == nil)
        #expect(rules.sideToMove(in: swapped) == .black)
        #expect(swapped.last == cell(6, 2))
        #expect(rules.outcome(of: swapped) == .ongoing)
        #expect(rules.legalMoves(in: swapped).count == 80)
    }

    @Test func swappingAStoneOnTheDiagonalLeavesItWhereItIs() {
        let swapped = play([place(4, 4), .swap])
        #expect(swapped.white.cells == [cell(4, 4)])
        #expect(swapped.black.count == 0)
    }

    @Test func aSwappedStoneIsTheSamePositionAsWhitePlayingThere() {
        let swapped = play([place(1, 5), .swap])
        let same = Rules.State(black: Rules.Cells(), white: Rules.Cells().inserting(cell(5, 1)), toMove: .black)
        #expect(swapped == same)
        #expect(swapped.hashValue == same.hashValue)
    }

    @Test func theSwapComesFirstForAStrongOpeningAndLastForAWeakOne() {
        let strong = rules.legalMoves(in: play([place(4, 4)]))
        #expect(strong.first == .swap)
        let weak = rules.legalMoves(in: play([place(0, 0)]))
        #expect(weak.last == .swap)
    }

    // MARK: - Positions

    @Test func theLastStoneTakesNoPartInWhatAPositionIs() {
        let a = play([place(4, 4), place(3, 3)])
        let b = Rules.State(black: a.black, white: a.white, toMove: .black, last: 5)
        #expect(a == b)
        #expect(a.hashValue == b.hashValue)
        #expect(a.last != b.last)
        // The same stones in a different order are one position.
        let c = play([place(1, 1), place(2, 2), place(4, 4), place(3, 3)])
        let d = play([place(4, 4), place(2, 2), place(1, 1), place(3, 3)])
        #expect(c == d)
    }

    @Test func positionsCarryTheirSideToMove() {
        let black = Rules.State(black: Rules.Cells(), white: Rules.Cells(), toMove: .black)
        let white = Rules.State(black: Rules.Cells(), white: Rules.Cells(), toMove: .white)
        #expect(black != white)
    }

    @Test func statesAndMovesSurviveSavingAndLoading() throws {
        let state = play([place(4, 4), .swap, place(0, 8), place(8, 0)])
        let decoded = try JSONDecoder().decode(Rules.State.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
        #expect(decoded.last == state.last)
        #expect(decoded.winner == state.winner)
        for move in [Rules.Move.swap, .place(0), .place(80)] {
            #expect(try JSONDecoder().decode(Rules.Move.self, from: JSONEncoder().encode(move)) == move)
        }
        let (won, _) = randomGame(seed: 3)
        let again = try JSONDecoder().decode(Rules.State.self, from: JSONEncoder().encode(won))
        #expect(rules.outcome(of: again) == rules.outcome(of: won))
    }

    @Test func aSavedGameResumesWithTheSwapStillOffered() throws {
        let state = play([place(3, 3)])
        let decoded = try JSONDecoder().decode(Rules.State.self, from: JSONEncoder().encode(state))
        #expect(Rules.offersSwap(in: decoded))
    }

    // MARK: - Move order and evaluation

    @Test func theMoveOrderIsTheSameEveryTimeAndCoversEveryCell() {
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            var generator = SeededGenerator(seed: seed)
            var state = rules.initialState()
            for _ in 0 ..< 20 {
                let moves = rules.legalMoves(in: state)
                #expect(moves == rules.legalMoves(in: state))
                let places = moves.compactMap { move -> Int? in if case .place(let c) = move { c } else { nil } }
                #expect(Set(places).count == places.count)
                #expect(places.count == 81 - state.black.count - state.white.count)
                state = rules.applying(moves[generator.index(below: moves.count)], to: state)
            }
        }
    }

    @Test func cellsBesideStonesAreTriedFirst() {
        let state = play([place(1, 1), place(7, 7)])
        let first = rules.legalMoves(in: state).prefix(10).compactMap { move -> Int? in
            if case .place(let c) = move { c } else { nil }
        }
        let near = Set(Rules.neighbours(of: cell(1, 1)) + Rules.neighbours(of: cell(7, 7)))
        #expect(first.contains { near.contains($0) })
    }

    @Test func anEmptyBoardIsLevelAndTheSideToMoveIsAheadASteadyAmount() {
        let state = rules.initialState()
        #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
        #expect(rules.evaluate(state, for: .black) > 0)
        let white = Rules.State(black: Rules.Cells(), white: Rules.Cells(), toMove: .white)
        #expect(rules.evaluate(white, for: .white) == rules.evaluate(state, for: .black))
    }

    @Test func evaluationIsTheNegationForTheOtherSide() {
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            var generator = SeededGenerator(seed: seed)
            var state = rules.initialState()
            for _ in 0 ..< 15 {
                let moves = rules.legalMoves(in: state)
                state = rules.applying(moves[generator.index(below: moves.count)], to: state)
                #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
            }
        }
    }

    @Test func bridgedStonesCountAsJoined() {
        // Two stones a bridge apart need one stone less than two stones that are not.
        var board = [UInt8](repeating: 0, count: 81)
        #expect(Rules.distance(board, for: .black) == 4)
        board[cell(3, 4)] = 1
        board[cell(5, 3)] = 1
        let bridged = Rules.distance(board, for: .black)
        board[cell(5, 3)] = 0
        board[cell(5, 6)] = 1
        let apart = Rules.distance(board, for: .black)
        #expect(bridged < apart)
    }

    @Test func aBlockedWallRaisesTheDistance() {
        var board = [UInt8](repeating: 0, count: 81)
        // White stones along a row make black's way down longer.
        for column in 0 ..< 8 { board[cell(4, column)] = 2 }
        #expect(Rules.distance(board, for: .black) > 4)
        // And white's own distance falls.
        #expect(Rules.distance(board, for: .white) < 4)
    }

    @Test func aFullChainIsDistanceZeroAndAStoneFromWinningIsOne() {
        var board = [UInt8](repeating: 0, count: 81)
        for row in 0 ..< 9 { board[cell(row, 4)] = 1 }
        #expect(Rules.distance(board, for: .black) == 0)
        board[cell(4, 4)] = 0
        #expect(Rules.distance(board, for: .black) == 1)
    }

    @Test func aCentralStoneIsWorthMoreThanACornerOne() {
        let centre = play([place(4, 4)])
        let corner = play([place(0, 0)])
        // Compare for black with the same side to move.
        #expect(rules.evaluate(centre, for: .black) > rules.evaluate(corner, for: .black))
    }

    // MARK: - The computer

    private func search(_ state: Rules.State, level: Level, seed: UInt64 = 1, game: Rules? = nil) throws -> SearchResult<Rules.Move> {
        let game = game ?? rules
        let settings = game.settings(for: level)
        let result = try AlphaBetaSearch(game: game).run(
            state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        return try #require(result)
    }

    @Test(arguments: Level.allCases)
    func everyLevelTakesTheStoneThatWins(level: Level) throws {
        var rows = empty
        for row in 0 ..< 9 where row != 5 { rows[row] = "....x...." }
        rows[0] = "....x...."
        rows[2] = "o...x...."
        let state = position(rows, toMove: .black)
        for seed in 1 ... 8 as ClosedRange<UInt64> {
            #expect(try search(state, level: level, seed: seed).move == place(5, 4))
        }
    }

    @Test(arguments: [Level.medium, .hard])
    func mediumAndHardStopAnImmediateLoss(level: Level) throws {
        // White's row along the top needs only (0, 8) to reach the right edge; black must take it.
        var rows = empty
        rows[0] = "oooooooo."
        let state = position(rows, toMove: .black)
        for seed in 1 ... 5 as ClosedRange<UInt64> {
            #expect(try search(state, level: level, seed: seed).move == place(0, 8))
        }
    }

    /// Searches to a fixed depth, so that a slow machine cannot change the answer.
    private func search(_ state: Rules.State, depth: Int, seed: UInt64 = 1) throws -> Rules.Move {
        try #require(try AlphaBetaSearch(game: rules).run(state, limits: SearchLimits(depth: depth), seed: seed)).move
    }

    @Test func theComputerTakesAStrongFirstStone() throws {
        let centre = play([place(4, 4)])
        for seed in 1 ... 5 as ClosedRange<UInt64> {
            #expect(try search(centre, level: .medium, seed: seed).move == .swap)
        }
        // What Hard sees, three stones deep.
        #expect(try search(centre, depth: 3) == .swap)
    }

    @Test(arguments: [Level.medium, .hard])
    func theComputerLeavesAWeakFirstStone(level: Level) throws {
        let corner = play([place(0, 0)])
        for seed in 1 ... 5 as ClosedRange<UInt64> {
            #expect(try search(corner, level: level, seed: seed).move != .swap)
        }
    }

    @Test(arguments: Level.allCases)
    func theComputerOnlyEverPlaysLegalMoves(level: Level) throws {
        var state = rules.initialState()
        var turn: UInt64 = 0
        while rules.outcome(of: state) == .ongoing {
            let result = try search(state, level: level, seed: 100 &+ turn)
            #expect(rules.legalMoves(in: state).contains(result.move))
            state = rules.applying(result.move, to: state)
            turn += 1
        }
        #expect(state.winner != nil)
    }

    @Test func theComputerOpeningIsNotSoStrongThatItIsSwappedAway() throws {
        // Looking two stones ahead it sees white's swap, so it keeps off the middle cell and
        // the six around it, which white would take.
        guard case .place(let opening) = try search(rules.initialState(), depth: 2) else {
            Issue.record("opened with a swap")
            return
        }
        let (dr, dc) = (Rules.row(of: opening) - 4, Rules.column(of: opening) - 4)
        #expect(max(abs(dr), abs(dc), abs(dr + dc)) >= 2)
    }

    private func game(black: Level, white: Level, seed: UInt64) throws -> Outcome {
        var state = rules.initialState()
        var turn: UInt64 = 0
        while rules.outcome(of: state) == .ongoing {
            let level = rules.sideToMove(in: state) == .black ? black : white
            state = rules.applying(try search(state, level: level, seed: seed &* 1000 &+ turn).move, to: state)
            turn += 1
        }
        return rules.outcome(of: state)
    }

    private func tally(_ strong: Level, against weak: Level, seeds: ClosedRange<UInt64>) throws -> (strong: Int, weak: Int) {
        var result = (strong: 0, weak: 0)
        for seed in seeds {
            for strongIsBlack in [true, false] {
                let outcome = try game(black: strongIsBlack ? strong : weak,
                                       white: strongIsBlack ? weak : strong, seed: seed)
                if case .win(let side) = outcome {
                    if (side == .black) == strongIsBlack { result.strong += 1 } else { result.weak += 1 }
                }
            }
        }
        return result
    }

    @Test func hardBeatsEasyOverManySeededGames() throws {
        let result = try tally(.hard, against: .easy, seeds: 1 ... 5)
        #expect(result.strong >= 8)
        #expect(result.weak <= 1)
    }

    @Test func mediumBeatsEasyMostOfTheTime() throws {
        let result = try tally(.medium, against: .easy, seeds: 1 ... 5)
        #expect(result.strong >= 7)
        #expect(result.strong > result.weak * 3)
    }

    @Test func aSeededGameRepeatsExactly() throws {
        #expect(try game(black: .easy, white: .medium, seed: 7) == game(black: .easy, white: .medium, seed: 7))
        let first = try search(rules.initialState(), level: .easy, seed: 5)
        #expect(try search(rules.initialState(), level: .easy, seed: 5).move == first.move)
    }

    @Test func hardAnswersWithinTwoSeconds() throws {
        let real = Hex()
        #expect(real.settings(for: .hard).limits.time! <= .seconds(2))
        let clock = ContinuousClock()
        var middle = real.initialState()
        var generator = SeededGenerator(seed: 11)
        for _ in 0 ..< 14 {
            let moves = real.legalMoves(in: middle)
            middle = real.applying(moves[generator.index(below: moves.count)], to: middle)
        }
        for state in [real.initialState(), real.applying(.place(40), to: real.initialState()), middle] {
            let took = try clock.measure {
                let settings = real.settings(for: .hard)
                _ = try AlphaBetaSearch(game: real).run(state, limits: settings.limits, seed: 1)
            }
            #expect(took < .milliseconds(2200))
        }
    }
}
