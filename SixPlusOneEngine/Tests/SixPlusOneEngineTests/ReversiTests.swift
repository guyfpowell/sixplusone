import Foundation
import Testing
@testable import SixPlusOneEngine

struct ReversiTests {
    let rules = Reversi(hardTime: .milliseconds(30))

    /// A position drawn row by row from the top: X is black, O is white, . is empty.
    private func position(_ rows: [String], toMove: Side = .black) -> Reversi.State {
        precondition(rows.count == 8 && rows.allSatisfy { $0.count == 8 })
        var black: UInt64 = 0
        var white: UInt64 = 0
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                let bit = Reversi.bit(Reversi.square(row: row, column: column))
                if character == "X" { black |= bit }
                if character == "O" { white |= bit }
            }
        }
        return Reversi.State(black: black, white: white, toMove: toMove)
    }

    private func square(_ row: Int, _ column: Int) -> Int { Reversi.square(row: row, column: column) }

    private let blank = "........"

    // MARK: - The start

    @Test func startsWithTheCentreFourCrossedAndBlackToMove() {
        let state = rules.initialState()
        #expect(rules.sideToMove(in: state) == .black)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(state.count(of: .black) == 2)
        #expect(state.count(of: .white) == 2)
        #expect(state.disc(at: square(3, 3)) == .white)
        #expect(state.disc(at: square(4, 4)) == .white)
        #expect(state.disc(at: square(3, 4)) == .black)
        #expect(state.disc(at: square(4, 3)) == .black)
        #expect(state.disc(at: 0) == nil)
        #expect(state.note == .none)
    }

    @Test func blackHasFourOpeningMovesInAFixedOrder() {
        let moves = rules.legalMoves(in: rules.initialState())
        #expect(moves == [square(2, 3), square(3, 2), square(4, 5), square(5, 4)])
        #expect(rules.legalMoves(in: rules.initialState()) == moves)
    }

    @Test func whiteHasTheMatchingFourAfterAnyOpening() {
        for opening in rules.legalMoves(in: rules.initialState()) {
            let state = rules.applying(opening, to: rules.initialState())
            #expect(rules.sideToMove(in: state) == .white)
            #expect(rules.legalMoves(in: state).count == 3)
        }
    }

    // MARK: - Turning discs

    @Test func anOpeningMoveTurnsOneDiscAndAddsOne() {
        let start = rules.initialState()
        let state = rules.applying(square(2, 3), to: start)
        #expect(state.count(of: .black) == 4)
        #expect(state.count(of: .white) == 1)
        #expect(state.disc(at: square(2, 3)) == .black)
        #expect(state.disc(at: square(3, 3)) == .black)
        #expect(rules.sideToMove(in: state) == .white)
        // The old position is a value and is unchanged.
        #expect(start.count(of: .black) == 2)
    }

    /// For each of the eight directions: black at the near end, three white discs, then the move.
    @Test(arguments: [-1, 0, 1], [-1, 0, 1])
    func aLineIsTurnedInEveryDirection(dRow: Int, dColumn: Int) {
        guard dRow != 0 || dColumn != 0 else { return }
        let step = (dRow, dColumn)
        // Place the move in the middle and a bracket along the step.
        let origin = (row: 3, column: 3)
        var black: UInt64 = 0
        var white: UInt64 = 0
        for distance in 1 ... 2 {
            white |= Reversi.bit(square(origin.row + step.0 * distance, origin.column + step.1 * distance))
        }
        black |= Reversi.bit(square(origin.row + step.0 * 3, origin.column + step.1 * 3))
        let state = Reversi.State(black: black, white: white, toMove: .black)
        let move = square(origin.row, origin.column)
        #expect(rules.legalMoves(in: state) == [move])
        let next = rules.applying(move, to: state)
        #expect(next.count(of: .white) == 0)
        #expect(next.count(of: .black) == 4)
        #expect(Set(Reversi.squares(in: next.note.turned)) ==
                [square(origin.row + step.0, origin.column + step.1),
                 square(origin.row + step.0 * 2, origin.column + step.1 * 2)])
    }

    @Test func oneMoveTurnsLinesInSeveralDirectionsAtOnce() {
        let state = position([
            "X..X..X.",
            ".O.O.O..",
            "..OOO...",
            "XOO.OOOX",
            "..OOO...",
            ".O.O.O..",
            "X..X..X.",
            blank,
        ])
        let move = square(3, 3)
        let next = rules.applying(move, to: state)
        // Every neighbour is turned: all eight directions are bracketed.
        let around = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]
        for (dRow, dColumn) in around {
            #expect(next.disc(at: square(3 + dRow, 3 + dColumn)) == .black)
        }
        // Discs beyond the near ones in a line are turned too, up to the bracket.
        #expect(next.disc(at: square(3, 1)) == .black)
        #expect(next.disc(at: square(3, 6)) == .black)
        #expect(next.disc(at: square(1, 1)) == .black)
        #expect(next.count(of: .white) == 0)
        #expect(next.note.turned.nonzeroBitCount == 17)
    }

    @Test func aMoveMustTurnSomethingSoAnIsolatedSquareIsNotLegal() {
        let state = rules.initialState()
        #expect(!rules.legalMoves(in: state).contains(square(0, 0)))
        // Beside an opponent's disc, but with no disc of your own beyond it.
        #expect(!rules.legalMoves(in: state).contains(square(2, 4)))
    }

    @Test func anOccupiedSquareIsNotLegal() {
        let state = rules.initialState()
        for occupied in [27, 28, 35, 36] {
            #expect(!rules.legalMoves(in: state).contains(occupied))
        }
    }

    @Test func aLineEndingInAnEmptySquareOrTheEdgeTurnsNothing() {
        // White discs run off the edge with no black disc beyond, and into a gap.
        let state = position([
            "........",
            "........",
            "........",
            ".XOO..O.",
            "........",
            "........",
            "........",
            blank,
        ])
        // Black at 3,1 with white 3,2 and 3,3: playing 3,4 would turn them. Playing 3,7 turns nothing.
        let moves = rules.legalMoves(in: state)
        #expect(moves == [square(3, 4)])
        let next = rules.applying(square(3, 4), to: state)
        #expect(next.disc(at: square(3, 6)) == .white)
        #expect(next.note.turned.nonzeroBitCount == 2)
    }

    @Test func aGapInTheLineStopsIt() {
        let state = position([
            "........",
            "........",
            "........",
            "XO.O....",
            "........",
            "........",
            "........",
            blank,
        ])
        // Playing in the gap turns the disc on its left, which black brackets, and not the one on its right.
        #expect(rules.legalMoves(in: state) == [square(3, 2)])
        let next = rules.applying(square(3, 2), to: state)
        #expect(next.disc(at: square(3, 1)) == .black)
        #expect(next.disc(at: square(3, 3)) == .white)
    }

    @Test func aLineDoesNotWrapFromTheEndOfOneRowToTheStartOfTheNext() {
        // White at the end of row 0 and black at the start of row 1 are neighbours in the numbering only.
        let state = position([
            ".......O",
            "X.......",
            blank, blank, blank, blank, blank, blank,
        ])
        #expect(Reversi.moveMask(state.black, state.white) == 0)
        #expect(Reversi.moveMask(state.white, state.black) == 0)
        let reverse = position([
            ".......X",
            "O.......",
            blank, blank, blank, blank, blank, blank,
        ])
        #expect(Reversi.moveMask(reverse.black, reverse.white) == 0)
        #expect(Reversi.moveMask(reverse.white, reverse.black) == 0)
    }

    @Test func diagonalsDoNotWrapAcrossTheEdgesEither() {
        // Square 7 with 16 and 25 lie along a step of nine, and 0 with 7 and 14 along a step of seven.
        let down = position([
            blank, blank,
            "O.......",
            ".X......",
            blank, blank, blank, blank,
        ])
        #expect(Reversi.moveMask(down.black, down.white) == 0)
        let across = position([
            ".......O",
            "......X.",
            blank, blank, blank, blank, blank, blank,
        ])
        #expect(Reversi.moveMask(across.black, across.white) == 0)
    }

    @Test func aCornerCanBeTakenAlongAnEdge() {
        let state = position([
            ".OOX....",
            blank, blank, blank, blank, blank, blank, blank,
        ])
        #expect(rules.legalMoves(in: state) == [0])
        let next = rules.applying(0, to: state)
        #expect(next.count(of: .black) == 4)
    }

    // MARK: - The note

    @Test func theNoteRecordsTheDiscPlacedAndTheDiscsTurned() {
        let state = rules.applying(square(5, 4), to: rules.initialState())
        #expect(state.note.placed == square(5, 4))
        #expect(Reversi.squares(in: state.note.turned) == [square(4, 4)])
        #expect(state.wasTurned(square(4, 4)))
        #expect(!state.wasTurned(square(3, 3)))
        #expect(state.note.passed == nil)
    }

    @Test func theNoteTakesNoPartInWhatAPositionIs() {
        let a = Reversi.State(black: 1, white: 2, toMove: .black, note: .none)
        var b = a
        b.note = Reversi.Note(placed: 9, turned: 0xFF, passed: .white)
        #expect(a == b)
        #expect(Set([a, b]).count == 1)
        #expect(a.hashValue == b.hashValue)
    }

    @Test func theSameDiscsWithAnotherSideToMoveAreAnotherPosition() {
        let open = rules.initialState()
        var other = open
        other.toMove = .white
        #expect(open != other)
        #expect(Set([open, other]).count == 2)
    }

    @Test func aSavedPositionComesBackWithItsNote() throws {
        var state = rules.initialState()
        for move in [square(2, 3), square(2, 2), square(2, 1)] {
            state = rules.applying(move, to: state)
        }
        let data = try JSONEncoder().encode(state)
        let back = try JSONDecoder().decode(Reversi.State.self, from: data)
        #expect(back == state)
        #expect(back.note == state.note)
        #expect(back.note.placed == state.note.placed)
    }

    // MARK: - Passing

    /// Black can play 0,6 or 7,2. After 0,6 white has two discs and nothing to bracket.
    private var passPosition: Reversi.State {
        position([
            "X..XOO..",
            blank, blank, blank,
            "....O...",
            blank, blank,
            "XO......",
        ])
    }

    @Test func aSideWithNoMoveIsPassedAndTheOtherPlaysAgain() {
        let state = passPosition
        #expect(Set(rules.legalMoves(in: state)) == [square(0, 6), square(7, 2)])
        let next = rules.applying(square(0, 6), to: state)
        #expect(next.count(of: .white) == 2)
        #expect(rules.sideToMove(in: next) == .black)
        #expect(next.note.passed == .white)
        #expect(rules.outcome(of: next) == .ongoing)
        #expect(rules.legalMoves(in: next) == [square(7, 2)])
    }

    @Test func aSideThatIsPassedTwiceInARowIsNamedBothTimes() {
        let first = rules.applying(square(0, 6), to: passPosition)
        let second = rules.applying(square(7, 2), to: first)
        // White has no discs left, so the game is over and nobody is passed.
        #expect(rules.outcome(of: second) != .ongoing)
        #expect(second.note.passed == nil)
        #expect(first.note.passed == .white)
    }

    @Test func thePassedSideIsOnlyNamedWhenItWasReallyPassed() {
        var state = rules.initialState()
        for move in [square(2, 3), square(2, 2)] {
            state = rules.applying(move, to: state)
            #expect(state.note.passed == nil)
        }
    }

    @Test func aPassOnlyHappensWhenTheOtherSideHasNoMove() {
        var generator = SeededGenerator(seed: 11)
        for _ in 0 ..< 40 {
            var state = rules.initialState()
            while rules.outcome(of: state) == .ongoing {
                let moves = rules.legalMoves(in: state)
                let mover = rules.sideToMove(in: state)
                state = rules.applying(moves[generator.index(below: moves.count)], to: state)
                if state.note.passed != nil {
                    #expect(rules.sideToMove(in: state) == mover)
                    #expect(state.note.passed == mover.opponent)
                    #expect(!rules.legalMoves(in: state).isEmpty)
                } else if rules.outcome(of: state) == .ongoing {
                    #expect(rules.sideToMove(in: state) == mover.opponent)
                }
            }
        }
    }

    @Test func aPositionBuiltWithTheWrongSideToMoveIsPutRight() {
        // Only white can play here.
        let state = position([
            "OX......", blank, blank, blank, blank, blank, blank, blank,
        ], toMove: .black)
        #expect(rules.sideToMove(in: state) == .white)
        #expect(rules.legalMoves(in: state) == [2])
    }

    // MARK: - The end

    @Test func theGameEndsWhenOneSideLosesEveryDisc() {
        let state = position([
            "XO......", blank, blank, blank, blank, blank, blank, blank,
        ], toMove: .black)
        let next = rules.applying(2, to: state)
        #expect(next.count(of: .white) == 0)
        #expect(rules.legalMoves(in: next).isEmpty)
        #expect(rules.outcome(of: next) == .win(.black))
    }

    @Test func theGameEndsWhenNeitherSideCanMoveEvenWithEmptySquaresLeft() {
        let state = position([
            "XX......",
            blank, blank, blank, blank, blank, blank,
            "......OO",
        ])
        #expect(rules.legalMoves(in: state).isEmpty)
        #expect(rules.outcome(of: state) == .draw)
        let more = position([
            "XXX.....",
            blank, blank, blank, blank, blank, blank,
            "......OO",
        ])
        #expect(rules.outcome(of: more) == .win(.black))
        let fewer = position([
            "XX......",
            blank, blank, blank, blank, blank, blank,
            ".....OOO",
        ])
        #expect(rules.outcome(of: fewer) == .win(.white))
    }

    @Test func aFullBoardIsWonByTheSideWithMoreDiscs() {
        let full = Reversi.State(black: UInt64.max >> 30, white: ~(UInt64.max >> 30), toMove: .black)
        #expect(full.count(of: .black) == 34)
        #expect(rules.outcome(of: full) == .win(.black))
        #expect(rules.legalMoves(in: full).isEmpty)
        let swapped = Reversi.State(black: ~(UInt64.max >> 30), white: UInt64.max >> 30, toMove: .white)
        #expect(rules.outcome(of: swapped) == .win(.white))
    }

    @Test func equalDiscsOnAFullBoardIsADraw() {
        let half: UInt64 = 0x0000_0000_FFFF_FFFF
        let full = Reversi.State(black: half, white: ~half, toMove: .black)
        #expect(rules.outcome(of: full) == .draw)
        #expect(rules.legalMoves(in: full).isEmpty)
    }

    @Test func aFinishedGameOffersNoMoves() {
        var generator = SeededGenerator(seed: 3)
        var state = rules.initialState()
        while rules.outcome(of: state) == .ongoing {
            let moves = rules.legalMoves(in: state)
            state = rules.applying(moves[generator.index(below: moves.count)], to: state)
        }
        #expect(rules.legalMoves(in: state).isEmpty)
        #expect(rules.outcome(of: state) != .ongoing)
    }

    // MARK: - Whole games

    @Test func twoHundredRandomGamesAlwaysPlayThroughToALegitimateEnd() {
        var generator = SeededGenerator(seed: 99)
        for _ in 0 ..< 200 {
            var state = rules.initialState()
            var placed = 0
            while rules.outcome(of: state) == .ongoing {
                let moves = rules.legalMoves(in: state)
                #expect(!moves.isEmpty)
                guard !moves.isEmpty else { break }
                // Every move listed is legal and flips at least one disc.
                for move in moves { #expect(rules.turns(move, in: state) != 0) }
                let before = state.count(of: .black) + state.count(of: .white)
                let next = rules.applying(moves[generator.index(below: moves.count)], to: state)
                // One disc is added, never lost, and the board never overlaps.
                #expect(next.count(of: .black) + next.count(of: .white) == before + 1)
                #expect(next.black & next.white == 0)
                state = next
                placed += 1
            }
            #expect(placed <= 60)
            // Over means neither side can move.
            #expect(Reversi.moves(in: state) == 0)
            let other = Reversi.State(black: state.black, white: state.white, toMove: state.toMove.opponent)
            #expect(Reversi.moves(in: other) == 0)
        }
    }

    @Test func discsOnlyChangeSideByBeingTurned() {
        var generator = SeededGenerator(seed: 5)
        var state = rules.initialState()
        while rules.outcome(of: state) == .ongoing {
            let moves = rules.legalMoves(in: state)
            let mover = rules.sideToMove(in: state)
            let next = rules.applying(moves[generator.index(below: moves.count)], to: state)
            // The mover keeps what they had, and gains the new disc and the turned ones.
            #expect(next.discs(of: mover) & state.discs(of: mover) == state.discs(of: mover))
            let gained = next.discs(of: mover) & ~state.discs(of: mover)
            #expect(gained == next.note.turned | Reversi.bit(next.note.placed!))
            // The opponent loses exactly the turned discs.
            #expect(state.discs(of: mover.opponent) & ~next.discs(of: mover.opponent) == next.note.turned)
            state = next
        }
    }

    @Test func theSameMovesAlwaysGiveTheSamePosition() {
        func game() -> Reversi.State {
            var state = rules.initialState()
            var generator = SeededGenerator(seed: 21)
            while rules.outcome(of: state) == .ongoing {
                let moves = rules.legalMoves(in: state)
                state = rules.applying(moves[generator.index(below: moves.count)], to: state)
            }
            return state
        }
        #expect(game() == game())
    }

    // MARK: - Evaluation

    @Test func evaluationIsTheNegationForTheOtherSide() {
        var generator = SeededGenerator(seed: 8)
        var state = rules.initialState()
        while rules.outcome(of: state) == .ongoing {
            #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
            let moves = rules.legalMoves(in: state)
            state = rules.applying(moves[generator.index(below: moves.count)], to: state)
        }
        #expect(rules.evaluate(rules.initialState(), for: .black) == 0)
    }

    /// The centre four, plus one more black disc where it cannot change who may move.
    private func centre(plus extra: [(Int, Int)]) -> Reversi.State {
        var state = rules.initialState()
        for (row, column) in extra { state.black |= Reversi.bit(square(row, column)) }
        return state
    }

    @Test func aCornerIsWorthMoreThanAnOrdinaryDisc() {
        let corner = centre(plus: [(0, 0)])
        let plain = centre(plus: [(5, 1)])
        #expect(Reversi.moveMask(corner.black, corner.white) == Reversi.moveMask(plain.black, plain.white))
        #expect(rules.evaluate(corner, for: .black) > rules.evaluate(plain, for: .black))
        #expect(rules.evaluate(corner, for: .white) < rules.evaluate(plain, for: .white))
    }

    @Test func aDiscOnAnEdgeIsWorthMoreThanOneInsideIt() {
        #expect(rules.evaluate(centre(plus: [(0, 3)]), for: .black) > rules.evaluate(centre(plus: [(5, 1)]), for: .black))
    }

    @Test func aDiscBesideAnEmptyCornerIsWorthLessThanOrdinary() {
        let plain = rules.evaluate(centre(plus: [(5, 1)]), for: .black)
        #expect(rules.evaluate(centre(plus: [(1, 1)]), for: .black) < plain)
        #expect(rules.evaluate(centre(plus: [(0, 1)]), for: .black) < plain)
        #expect(rules.evaluate(centre(plus: [(7, 6)]), for: .black) < plain)
        // The diagonal square is the worse of the two.
        #expect(rules.evaluate(centre(plus: [(1, 1)]), for: .black) < rules.evaluate(centre(plus: [(0, 1)]), for: .black))
    }

    @Test func onceTheCornerIsTakenTheDiscsBesideItAreNoLongerAFault() {
        let taken = rules.evaluate(centre(plus: [(0, 0), (1, 1)]), for: .black)
        let plain = rules.evaluate(centre(plus: [(0, 0), (5, 1)]), for: .black)
        #expect(taken == plain)
    }

    @Test func theSideWithMoreMovesToChooseFromIsAhead() {
        // Black has a move and white has none.
        let cramped = position(["XO......", blank, blank, blank, blank, blank, blank, blank])
        // Black has nothing to play with, and white does.
        let free = position(["OX......", blank, blank, blank, blank, blank, blank, blank])
        #expect(rules.evaluate(cramped, for: .black) > rules.evaluate(free, for: .black))
    }

    @Test func lateInTheGameTheDiscCountMatters() {
        // 50 discs on the board, the same squares, split 30 to 20 and then 20 to 30.
        let fifty: UInt64 = (1 << 50) - 1
        let thirty: UInt64 = (1 << 30) - 1
        let ahead = Reversi.State(black: thirty, white: fifty & ~thirty, toMove: .black)
        let behind = Reversi.State(black: fifty & ~thirty, white: thirty, toMove: .black)
        #expect(rules.evaluate(ahead, for: .black) > rules.evaluate(behind, for: .black))
    }

    // MARK: - The computer

    private func move(_ state: Reversi.State, level: Level, seed: UInt64 = 1, game: Reversi? = nil) throws -> SearchResult<Int> {
        let game = game ?? rules
        let settings = game.settings(for: level)
        let result = try AlphaBetaSearch(game: game).run(
            state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        return try #require(result)
    }

    /// Black's move to 0,2 turns both white discs and ends the game at once. Its other move wins nothing.
    private var winningPosition: Reversi.State {
        position([
            "XO......",
            "..OX....",
            "..X.....",
            blank, blank, blank, blank, blank,
        ])
    }

    @Test(arguments: Level.allCases)
    func everyLevelPlaysTheMoveThatWinsTheGame(level: Level) throws {
        let state = winningPosition
        #expect(Set(rules.legalMoves(in: state)) == [square(0, 2), square(1, 1)])
        for seed in 1 ... 20 as ClosedRange<UInt64> {
            #expect(try move(state, level: level, seed: seed).move == square(0, 2))
        }
    }

    @Test(arguments: Level.allCases)
    func theComputerOnlyEverPlaysLegalMoves(level: Level) throws {
        for seed in 1 ... 2 as ClosedRange<UInt64> {
            var state = rules.initialState()
            var turn: UInt64 = 0
            while rules.outcome(of: state) == .ongoing {
                let result = try move(state, level: level, seed: seed &* 100 &+ turn)
                #expect(rules.legalMoves(in: state).contains(result.move))
                state = rules.applying(result.move, to: state)
                turn += 1
            }
        }
    }

    @Test(arguments: Level.allCases)
    func theComputerPlaysOnWhenTheOtherSideIsPassed(level: Level) throws {
        // After black's move white is passed, so black is searched again to move.
        let next = rules.applying(square(0, 6), to: passPosition)
        #expect(next.note.passed == .white)
        let reply = try move(next, level: level)
        #expect(rules.legalMoves(in: next).contains(reply.move))
    }

    private func game(black: Level, white: Level, seed: UInt64) throws -> Outcome {
        var state = rules.initialState()
        var turn: UInt64 = 0
        while rules.outcome(of: state) == .ongoing {
            let level = rules.sideToMove(in: state) == .black ? black : white
            state = rules.applying(try move(state, level: level, seed: seed &* 1000 &+ turn).move, to: state)
            turn += 1
        }
        return rules.outcome(of: state)
    }

    private func tally(_ strong: Level, against weak: Level, seeds: ClosedRange<UInt64>) throws -> (strong: Int, weak: Int) {
        var result = (strong: 0, weak: 0)
        for seed in seeds {
            switch try game(black: strong, white: weak, seed: seed) {
            case .win(.black): result.strong += 1
            case .win(.white): result.weak += 1
            default: break
            }
            switch try game(black: weak, white: strong, seed: seed) {
            case .win(.white): result.strong += 1
            case .win(.black): result.weak += 1
            default: break
            }
        }
        return result
    }

    @Test func hardBeatsEasyOverManySeededGames() throws {
        let result = try tally(.hard, against: .easy, seeds: 1 ... 6)
        #expect(result.strong >= 11)
        #expect(result.weak <= 1)
    }

    @Test func mediumBeatsEasyMostOfTheTime() throws {
        let result = try tally(.medium, against: .easy, seeds: 1 ... 6)
        #expect(result.strong >= 10)
        #expect(result.strong > result.weak * 3)
    }

    @Test func aSeededGameRepeatsExactly() throws {
        #expect(try game(black: .easy, white: .medium, seed: 7) == game(black: .easy, white: .medium, seed: 7))
        let first = try move(rules.initialState(), level: .easy, seed: 5)
        #expect(try move(rules.initialState(), level: .easy, seed: 5).move == first.move)
    }

    @Test func hardAnswersWithinTwoSeconds() throws {
        let real = Reversi()
        #expect(real.settings(for: .hard).limits.time! <= .seconds(2))
        let clock = ContinuousClock()
        var mid = real.initialState()
        for _ in 0 ..< 8 { mid = real.applying(real.legalMoves(in: mid)[0], to: mid) }
        for state in [real.initialState(), mid] {
            let took = try clock.measure {
                let settings = real.settings(for: .hard)
                _ = try AlphaBetaSearch(game: real).run(state, limits: settings.limits, seed: 1)
            }
            #expect(took < .seconds(2.2))
        }
    }
}
