import Foundation
import Testing
@testable import SixPlusOneEngine

struct DraughtsTests {
    typealias Rules = Draughts
    let rules = Draughts(hardTime: .milliseconds(30))

    private func sq(_ row: Int, _ column: Int) -> Int { Rules.square(row: row, column: column) }

    private func bits(_ squares: [Int]) -> UInt64 { squares.reduce(0) { $0 | Rules.bit($1) } }

    private func move(_ from: (Int, Int), _ to: (Int, Int)) -> Rules.Move {
        Rules.Move(from: sq(from.0, from.1), to: sq(to.0, to.1))
    }

    /// A position drawn row by row from the top: x is a black man, X a black king, o a white
    /// man, O a white king and . an empty square.
    private func position(_ rows: [String], toMove: Side = .black, quiet: Int = 0) -> Rules.State {
        precondition(rows.count == 8 && rows.allSatisfy { $0.count == 8 })
        var state = Rules.State(black: 0, white: 0, toMove: toMove, quiet: quiet)
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                let square = sq(row, column)
                let bit = Rules.bit(square)
                switch character {
                case "x": state.black |= bit
                case "X": state.black |= bit; state.kings |= bit
                case "o": state.white |= bit
                case "O": state.white |= bit; state.kings |= bit
                default: break
                }
            }
        }
        return state
    }

    private func targets(_ state: Rules.State, from square: Int) -> Set<Int> {
        Set(rules.legalMoves(in: state).filter { $0.from == square }.map(\.to))
    }

    private func play(_ moves: [Rules.Move], from start: Rules.State? = nil) -> Rules.State {
        var current = start ?? rules.initialState()
        for move in moves {
            #expect(rules.legalMoves(in: current).contains(move), "\(move) should be legal")
            current = rules.applying(move, to: current)
        }
        return current
    }

    // MARK: - The board

    @Test func thirtyTwoSquaresArePlayedOn() {
        let playable = (0 ..< 64).filter(Rules.isPlayable)
        #expect(playable.count == 32)
        // The dark square is at each player's left: bottom left, and top right from white's side.
        #expect(Rules.isPlayable(sq(7, 0)))
        #expect(!Rules.isPlayable(sq(0, 0)))
        #expect(Rules.isPlayable(sq(0, 1)))
    }

    @Test func squaresAreNumberedAlongTheRows() {
        #expect(Rules.square(row: 0, column: 0) == 0)
        #expect(Rules.square(row: 7, column: 7) == 63)
        for square in 0 ..< 64 {
            #expect(Rules.square(row: Rules.row(of: square), column: Rules.column(of: square)) == square)
        }
        #expect(Rules.squares(in: bits([5, 1, 40])) == [1, 5, 40])
    }

    @Test func eachSideStartsWithTwelveOnItsNearestThreeRows() {
        let state = rules.initialState()
        #expect(state.black.nonzeroBitCount == 12)
        #expect(state.white.nonzeroBitCount == 12)
        #expect(state.black & state.white == 0)
        #expect(state.kings == 0)
        #expect(state.toMove == .black)
        for square in Rules.squares(in: state.black) {
            #expect(Rules.row(of: square) >= 5)
            #expect(Rules.isPlayable(square))
        }
        for square in Rules.squares(in: state.white) {
            #expect(Rules.row(of: square) <= 2)
            #expect(Rules.isPlayable(square))
        }
        #expect(state.piece(at: sq(7, 0)) == .black)
        #expect(state.piece(at: sq(0, 1)) == .white)
        #expect(state.piece(at: sq(3, 2)) == nil)
    }

    @Test func blackHasSevenOpeningMoves() {
        let moves = rules.legalMoves(in: rules.initialState())
        #expect(moves.count == 7)
        #expect(!moves.contains { $0.isJump })
        #expect(rules.outcome(of: rules.initialState()) == .ongoing)
    }

    @Test func whiteHasSevenReplies() {
        let state = rules.applying(move((5, 0), (4, 1)), to: rules.initialState())
        #expect(rules.sideToMove(in: state) == .white)
        #expect(rules.legalMoves(in: state).count == 7)
    }

    // MARK: - Sliding

    @Test func aManSlidesOneSquareForwardOnly() {
        let black = position([
            "........", "........", "........", "........",
            "........", "...x....", "........", "........",
        ])
        // Black moves up the board.
        #expect(targets(black, from: sq(5, 3)) == [sq(4, 2), sq(4, 4)])

        let white = position([
            "........", "........", "........", "...o....",
            "........", "........", "........", "........",
        ], toMove: .white)
        #expect(targets(white, from: sq(3, 3)) == [sq(4, 2), sq(4, 4)])
    }

    @Test func aManCannotSlideOntoAPieceOrOffTheBoard() {
        let state = position([
            "........", "........", "........", "........",
            ".x.....x", "x.x.....", "........", "........",
        ])
        // (5,0) is hemmed in by its own man; (5,2) has one free square; (4,7) is on the edge.
        #expect(targets(state, from: sq(5, 0)).isEmpty)
        #expect(targets(state, from: sq(5, 2)) == [sq(4, 3)])
        #expect(targets(state, from: sq(4, 1)) == [sq(3, 0), sq(3, 2)])
        #expect(targets(state, from: sq(4, 7)) == [sq(3, 6)])
        let blocked = position([
            "........", "........", "........", "........",
            "..o.o...", "...x....", "........", "........",
        ])
        // Both squares ahead hold a piece and the far side of each is empty, so it must jump.
        #expect(targets(blocked, from: sq(5, 3)) == [sq(3, 1), sq(3, 5)])
    }

    @Test func aKingSlidesInAllFourDirections() {
        let state = position([
            "........", "........", "........", "........",
            "...X....", "........", "........", "........",
        ])
        #expect(targets(state, from: sq(4, 3)) == [sq(3, 2), sq(3, 4), sq(5, 2), sq(5, 4)])
        let edge = position([
            "........", "........", "........", "........",
            "........", "........", "........", "X.......",
        ])
        #expect(targets(edge, from: sq(7, 0)) == [sq(6, 1)])
    }

    @Test func aSlideChangesTheSideToMove() {
        let state = rules.applying(move((5, 2), (4, 3)), to: rules.initialState())
        #expect(state.toMove == .white)
        #expect(state.piece(at: sq(4, 3)) == .black)
        #expect(state.piece(at: sq(5, 2)) == nil)
        #expect(state.quiet == 1)
        #expect(state.note.from == sq(5, 2) && state.note.to == sq(4, 3))
        #expect(state.jumper == nil && state.taken == 0)
    }

    // MARK: - Capturing

    @Test func aManJumpsForwardOverAnOpponentAndTakesIt() {
        let state = position([
            "........", "........", "........", "..o.....",
            "........", "...x....", "........", "........",
        ])
        // The man at (5,3) is not beside (3,2). Move it up first.
        let beside = position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "........", "........",
        ])
        #expect(targets(state, from: sq(5, 3)) == [sq(4, 2), sq(4, 4)])
        #expect(targets(beside, from: sq(4, 3)) == [sq(2, 1)])
        let after = rules.applying(move((4, 3), (2, 1)), to: beside)
        #expect(after.white == 0)
        #expect(after.piece(at: sq(2, 1)) == .black)
        #expect(after.piece(at: sq(3, 2)) == nil)
        #expect(after.toMove == .white)
        #expect(after.note.captured == Rules.bit(sq(3, 2)))
        #expect(after.quiet == 0)
    }

    @Test func aManCannotJumpBackwards() {
        let state = position([
            "........", "........", "........", "........",
            "...x....", "..o.....", "........", "........",
        ])
        // The white man is behind the black one.
        #expect(targets(state, from: sq(4, 3)) == [sq(3, 2), sq(3, 4)])
        #expect(!rules.legalMoves(in: state).contains { $0.isJump })
    }

    @Test func aKingJumpsBackwards() {
        let state = position([
            "........", "........", "........", "........",
            "...X....", "..o.....", "........", "........",
        ])
        let moves = rules.legalMoves(in: state)
        #expect(moves == [move((4, 3), (6, 1))])
    }

    @Test func aJumpNeedsAnEmptySquareBeyond() {
        let state = position([
            "........", "........", "........", "..o.....",
            ".o.x....", "........", "........", "........",
        ])
        #expect(targets(state, from: sq(4, 3)).contains(sq(2, 1)))
        let covered = position([
            "........", "........", ".o......", "..o.....",
            "...x....", "........", "........", "........",
        ])
        #expect(!rules.legalMoves(in: covered).contains { $0.isJump })
        #expect(targets(covered, from: sq(4, 3)) == [sq(3, 4)])
    }

    @Test func aManCannotJumpItsOwnPiece() {
        let state = position([
            "........", "........", "........", "..x.....",
            "...x....", "........", "........", "........",
        ])
        #expect(!rules.legalMoves(in: state).contains { $0.isJump })
    }

    @Test func aCaptureMustBeMade() {
        let state = position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "......x.", "........",
        ])
        // The man at (6,6) could slide, but a capture is on, so only the jump is offered.
        let moves = rules.legalMoves(in: state)
        #expect(moves == [move((4, 3), (2, 1))])
        #expect(Rules.mustJump(in: state))
        #expect(Rules.destinations(from: sq(6, 6), in: state) == 0)
        #expect(Rules.destinations(from: sq(4, 3), in: state) == Rules.bit(sq(2, 1)))
    }

    @Test func noCaptureMeansNoMustJump() {
        #expect(!Rules.mustJump(in: rules.initialState()))
        #expect(Rules.destinations(from: sq(5, 2), in: rules.initialState())
                == bits([sq(4, 1), sq(4, 3)]))
    }

    @Test func thePlayerChoosesWhichCaptureToMake() {
        let state = position([
            "........", "........", "........", "........",
            ".o.o....", "..x.....", "........", "........",
        ])
        #expect(Set(rules.legalMoves(in: state)) == [move((5, 2), (3, 0)), move((5, 2), (3, 4))])
    }

    // MARK: - Multi-jumps

    /// Black at (6,1) jumps (5,2) to (4,3), then (3,4)... laid out as a ladder of white men.
    private var ladder: Rules.State {
        position([
            "........", "........", "..o.....", "........",
            "..o.....", "........", "x.......", "........",
        ])
    }

    private var doubleJump: Rules.State {
        position([
            "........", "........", "........", "..o.....",
            "........", "..o.....", "...x....", "........",
        ])
    }

    @Test func aRunOfJumpsKeepsTheSameSideToMove() {
        // Black (6,3) jumps (5,2) to (4,1), then (3,2) to (2,3).
        let first = rules.applying(move((6, 3), (4, 1)), to: doubleJump)
        #expect(first.toMove == .black)
        #expect(first.jumper == sq(4, 1))
        #expect(rules.outcome(of: first) == .ongoing)
        #expect(first.taken == Rules.bit(sq(5, 2)))
        // The piece jumped is still on the board.
        #expect(first.piece(at: sq(5, 2)) == .white)
        #expect(first.count(of: .white) == 1)
        #expect(first.isTaken(sq(5, 2)))
        #expect(first.note.captured == 0)

        let last = rules.applying(move((4, 1), (2, 3)), to: first)
        #expect(last.toMove == .white)
        #expect(last.jumper == nil && last.taken == 0)
        #expect(last.white == 0)
        #expect(last.piece(at: sq(2, 3)) == .black)
        #expect(last.note.captured == bits([sq(5, 2), sq(3, 2)]))
    }

    @Test func onlyTheJumperMayGoOnAndOnlyByJumping() {
        let first = rules.applying(move((6, 3), (4, 1)), to: doubleJump)
        #expect(rules.legalMoves(in: first) == [move((4, 1), (2, 3))])
        // Other pieces, and slides, are not offered.
        let withSpare = position([
            "........", "........", "........", "..o.....",
            "........", "..o.....", "...x....", ".......x",
        ])
        let started = rules.applying(move((6, 3), (4, 1)), to: withSpare)
        #expect(rules.legalMoves(in: started).allSatisfy { $0.from == sq(4, 1) && $0.isJump })
        #expect(Rules.destinations(from: sq(7, 7), in: started) == 0)
    }

    @Test func aRunEndsWhenNoJumpFollows() {
        let state = position([
            "........", "........", "........", "........",
            "........", "..o.....", "...x....", "........",
        ])
        let after = rules.applying(move((6, 3), (4, 1)), to: state)
        #expect(after.toMove == .white)
        #expect(after.jumper == nil)
    }

    @Test func aPieceJumpedIsNotJumpedTwice() {
        // A king could go round a square of white men; each may be taken only once.
        let ring = position([
            "........", "........", "........", "..o.....",
            "........", "..o.o...", "...X....", "........",
        ])
        // King (6,3): over (5,2) to (4,1); then over (3,2)? That is (4,1)->(2,3): over (3,2). Then
        // (2,3) over... the jumped pieces stay put and cannot be jumped again.
        let first = rules.applying(move((6, 3), (4, 1)), to: ring)
        #expect(first.isTaken(sq(5, 2)))
        for step in rules.legalMoves(in: first) {
            #expect(step.over != sq(5, 2))
        }
    }

    @Test func aJumpedPieceStillBlocksTheWay() {
        // The white man at (5,2) has been jumped: nothing may land on it before the turn ends.
        var state = position([
            "........", "........", "........", "........",
            "x.......", "..o.....", "........", "........",
        ])
        state.taken = Rules.bit(sq(5, 2))
        state.jumper = sq(4, 1)
        state.black = Rules.bit(sq(4, 1))
        state.kings = Rules.bit(sq(4, 1))
        #expect(rules.legalMoves(in: state).isEmpty)
    }

    @Test func threeJumpsInARunAreOneTurn() {
        // Black man at (7,0)... a zig-zag: over (6,1) to (5,2), over (4,3) to (3,4), over (2,3) to (1,2).
        let state = position([
            "........", "........", "...o....", "........",
            "...o....", "........", ".o......", "x.......",
        ])
        let one = rules.applying(move((7, 0), (5, 2)), to: state)
        #expect(one.toMove == .black && one.jumper == sq(5, 2))
        let two = rules.applying(move((5, 2), (3, 4)), to: one)
        #expect(two.toMove == .black && two.jumper == sq(3, 4))
        let three = rules.applying(move((3, 4), (1, 2)), to: two)
        #expect(three.toMove == .white)
        #expect(three.white == 0)
        #expect(three.note.captured == bits([sq(6, 1), sq(4, 3), sq(2, 3)]))
        #expect(rules.outcome(of: three) == .win(.black))
    }

    // MARK: - Kings

    @Test func aManIsCrownedOnTheFarRowAndTheTurnEnds() {
        let state = position([
            "........", ".x......", "........", "........",
            "........", "........", "........", "o.......",
        ])
        let after = rules.applying(move((1, 1), (0, 0)), to: state)
        #expect(after.isKing(at: sq(0, 0)))
        #expect(after.note.crowned)
        #expect(after.toMove == .white)
        #expect(after.quiet == 0)
    }

    @Test func whiteIsCrownedOnTheBottomRow() {
        let state = position([
            "x.......", "........", "........", "........",
            "........", "........", ".o......", "........",
        ], toMove: .white)
        let after = rules.applying(move((6, 1), (7, 2)), to: state)
        #expect(after.isKing(at: sq(7, 2)))
        #expect(after.note.crowned)
    }

    @Test func crowningByAJumpEndsTheTurnEvenWithAnotherJumpOn() {
        // Black jumps (1,2) to land on (0,3)... then, as a king, could jump (1,4) back: it must stop.
        let state = position([
            "........", "..o.o...", "...x....", "........",
            "........", "........", "........", "........",
        ])
        let after = rules.applying(move((2, 3), (0, 1)), to: state)
        #expect(after.isKing(at: sq(0, 1)))
        #expect(after.note.crowned)
        #expect(after.toMove == .white)
        #expect(after.jumper == nil)
        #expect(after.white == Rules.bit(sq(1, 4)))
        #expect(after.quiet == 0)
    }

    @Test func aKingIsNotCrownedAgain() {
        let state = position([
            "........", "........", "........", "........",
            "........", "........", "........", "......X.",
        ])
        let top = rules.applying(move((7, 6), (6, 5)), to: state)
        #expect(!top.note.crowned)
        #expect(top.quiet == 1)
    }

    @Test func aKingKeepsMovingAsAKing() {
        let state = position([
            "........", "........", "........", "........",
            "........", "........", "........", "......X.",
        ])
        let after = play([move((7, 6), (6, 5))], from: state)
        #expect(after.isKing(at: sq(6, 5)))
        #expect(!after.isKing(at: sq(7, 6)))
    }

    // MARK: - Winning and drawing

    @Test func youWinWhenTheOpponentHasNoPiecesLeft() {
        let state = position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "........", "........",
        ])
        let after = rules.applying(move((4, 3), (2, 1)), to: state)
        #expect(rules.outcome(of: after) == .win(.black))
        #expect(rules.legalMoves(in: after).isEmpty)
    }

    @Test func aManOnTheLastRowCannotMove() {
        let stuck = position([
            "........", "........", "........", "........",
            "........", "........", "........", "...o....",
        ], toMove: .white)
        #expect(rules.legalMoves(in: stuck).isEmpty)
        #expect(rules.outcome(of: stuck) == .win(.black))
    }

    @Test func aBlockedSideLosesEvenWithPiecesLeft() {
        let covered = position([
            "........", ".o......", "x.x.....", "...x....",
            "x.......", "........", "........", "........",
        ], toMove: .white)
        // (1,1) over (2,2) lands on (3,3), which is held; over (2,0) would leave the board.
        #expect(rules.legalMoves(in: covered).isEmpty)
        #expect(rules.outcome(of: covered) == .win(.black))
    }

    @Test func aSideWithPiecesThatCanMoveIsNotBlocked() {
        #expect(rules.outcome(of: rules.initialState()) == .ongoing)
    }

    @Test func fortyMovesEachWithoutACaptureOrCrowningIsADraw() {
        let state = position([
            "........", "........", "........", "........",
            "........", "........", "........", "......XO",
        ])
        var late = state
        late.quiet = 79
        #expect(rules.outcome(of: late) == .ongoing)
        let drawn = rules.applying(move((7, 6), (6, 5)), to: late)
        #expect(drawn.quiet == 80)
        #expect(rules.outcome(of: drawn) == .draw)
        #expect(rules.legalMoves(in: drawn).isEmpty)
    }

    @Test func aCaptureResetsTheDrawCount() {
        var state = position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "........", "......X.",
        ])
        state.quiet = 60
        let after = rules.applying(move((4, 3), (2, 1)), to: state)
        #expect(after.quiet == 0)
    }

    @Test func aCrowningResetsTheDrawCount() {
        var state = position([
            "........", ".x......", "........", "........",
            "........", "........", "........", "o.....O.",
        ])
        state.quiet = 70
        let after = rules.applying(move((1, 1), (0, 0)), to: state)
        #expect(after.quiet == 0)
    }

    @Test func aSlideAddsToTheDrawCount() {
        let after = play([move((5, 0), (4, 1)), move((2, 1), (3, 0))])
        #expect(after.quiet == 2)
    }

    @Test func aSideWithNoMoveOnTheLastStepStillLoses() {
        var stuck = position([
            "........", "........", "........", "........",
            "........", "........", "........", "...o....",
        ], toMove: .white)
        stuck.quiet = 80
        #expect(rules.outcome(of: stuck) == .win(.black))
    }

    // MARK: - Positions

    @Test func theDrawCountAndLastMoveAreIgnoredUntilTheLimitIsNear() {
        let a = rules.initialState()
        var b = a
        b.quiet = 5
        b.note = Rules.Note(from: 1, to: 2, captured: 4, crowned: true)
        #expect(a == b)
        #expect(a.hashValue == b.hashValue)
        b.quiet = 75
        #expect(a != b)
        var c = a
        c.toMove = .white
        #expect(a != c)
        var d = a
        d.kings = 1
        #expect(a != d)
    }

    @Test func aRunInProgressIsADifferentPosition() {
        let first = rules.applying(move((6, 3), (4, 1)), to: doubleJump)
        var other = first
        other.jumper = nil
        #expect(first != other)
        var changed = first
        changed.taken = 0
        #expect(first != changed)
    }

    @Test func statesAndMovesSurviveSavingAndLoading() throws {
        let states = [rules.initialState(), rules.applying(move((6, 3), (4, 1)), to: doubleJump),
                      play([move((5, 0), (4, 1)), move((2, 1), (3, 0))])]
        for state in states {
            let loaded = try JSONDecoder().decode(Rules.State.self, from: JSONEncoder().encode(state))
            #expect(loaded == state)
            #expect(loaded.note == state.note)
            #expect(loaded.jumper == state.jumper)
            #expect(loaded.quiet == state.quiet)
        }
        let step = move((6, 3), (4, 1))
        #expect(try JSONDecoder().decode(Rules.Move.self, from: JSONEncoder().encode(step)) == step)
    }

    // MARK: - Whole games

    private func randomGame(seed: UInt64) -> (state: Rules.State, plies: Int) {
        var generator = SeededGenerator(seed: seed)
        var state = rules.initialState()
        var plies = 0
        while rules.outcome(of: state) == .ongoing && plies < 4000 {
            let moves = rules.legalMoves(in: state)
            #expect(!moves.isEmpty)
            let before = state
            state = rules.applying(moves[generator.index(below: moves.count)], to: state)
            #expect(state.black & state.white == 0)
            #expect(state.kings & ~(state.black | state.white) == 0)
            #expect((state.black | state.white) & ~(0 ..< 64).filter(Rules.isPlayable).reduce(0) { $0 | Rules.bit($1) } == 0)
            for side in Side.allCases {
                #expect(state.pieces(of: side).nonzeroBitCount <= before.pieces(of: side).nonzeroBitCount)
                #expect(state.pieces(of: side).nonzeroBitCount <= 12)
            }
            plies += 1
        }
        return (state, plies)
    }

    @Test func randomGamesAlwaysStayLegalAndEnd() {
        var blackWon = false
        var whiteWon = false
        var drawn = false
        for seed in 1 ... 120 as ClosedRange<UInt64> {
            let game = randomGame(seed: seed)
            #expect(game.plies < 4000)
            #expect(rules.outcome(of: game.state) != .ongoing)
            #expect(rules.legalMoves(in: game.state).isEmpty)
            let outcome = rules.outcome(of: game.state)
            blackWon = blackWon || outcome == .win(.black)
            whiteWon = whiteWon || outcome == .win(.white)
            drawn = drawn || outcome == .draw
        }
        #expect(blackWon && whiteWon)
        _ = drawn
    }

    @Test func legalMovesComeInTheSameOrderEveryTime() {
        for state in [rules.initialState(), doubleJump, ladder] {
            #expect(rules.legalMoves(in: state) == rules.legalMoves(in: state))
        }
    }

    @Test func everyLegalMoveIsDistinct() {
        for state in [rules.initialState(), ladder] {
            let moves = rules.legalMoves(in: state)
            #expect(Set(moves).count == moves.count)
        }
    }

    @Test func capturesAreListedBeforeSlides() {
        // Whenever there are jumps, there are only jumps; and the order puts them first anyway.
        var generator = SeededGenerator(seed: 3)
        var state = rules.initialState()
        for _ in 0 ..< 60 where rules.outcome(of: state) == .ongoing {
            let moves = rules.legalMoves(in: state)
            if moves.contains(where: { $0.isJump }) { #expect(moves.allSatisfy { $0.isJump }) }
            state = rules.applying(moves[generator.index(below: moves.count)], to: state)
        }
    }

    // MARK: - Evaluation

    @Test func theOpeningIsLevelAndEvaluationIsNegatedForTheOtherSide() {
        let start = rules.initialState()
        #expect(rules.evaluate(start, for: .black) == 0)
        for state in [start, doubleJump, ladder, rules.applying(move((5, 0), (4, 1)), to: start)] {
            #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
        }
    }

    @Test func anExtraPieceIsWorthHavingAndAKingMore() {
        let level = position([
            "........", "........", "..o.....", "........",
            "........", "........", "...x....", "........",
        ], toMove: .white)
        var extra = level
        extra.black |= Rules.bit(sq(7, 2))
        #expect(rules.evaluate(extra, for: .black) > rules.evaluate(level, for: .black))
        var king = level
        king.kings |= Rules.bit(sq(6, 3))
        #expect(rules.evaluate(king, for: .black) > rules.evaluate(level, for: .black))
        #expect(rules.evaluate(king, for: .white) < rules.evaluate(level, for: .white))
    }

    @Test func aManFurtherUpTheBoardIsWorthMore() {
        let back = position([
            "........", "........", "........", "........",
            "........", "........", "...x....", "........",
        ], toMove: .white)
        let forward = position([
            "........", "........", "........", "...x....",
            "........", "........", "........", "........",
        ], toMove: .white)
        #expect(rules.evaluate(forward, for: .black) > rules.evaluate(back, for: .black))
    }

    @Test func piecesAlreadyJumpedDoNotCount() {
        let first = rules.applying(move((6, 3), (4, 1)), to: doubleJump)
        var withoutTaken = first
        withoutTaken.white &= ~first.taken
        withoutTaken.taken = 0
        withoutTaken.jumper = nil
        // Compare on the same footing: the pieces count the same once removed.
        let a = rules.evaluate(first, for: .black)
        let b = rules.evaluate(withoutTaken, for: .black)
        #expect(abs(a - b) <= 80)
        #expect(a > rules.evaluate(doubleJump, for: .black))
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
    func everyLevelMakesTheOnlyLegalCapture(level: Level) throws {
        let state = position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "......x.", "........",
        ])
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            #expect(try search(state, level: level, seed: seed).move == move((4, 3), (2, 1)))
        }
    }

    @Test(arguments: Level.allCases)
    func theComputerGoesOnJumpingWithTheSamePiece(level: Level) throws {
        let first = rules.applying(move((6, 3), (4, 1)), to: doubleJump)
        #expect(try search(first, level: level).move == move((4, 1), (2, 3)))
    }

    /// Black may take one piece or two. The double jump wins more.
    private var takeOneOrTwo: Rules.State {
        position([
            "........", "........", "...o....", "........",
            ".o.o....", "..x.....", "........", "........",
        ])
    }

    @Test(arguments: [Level.medium, .hard])
    func theStrongerLevelsTakeTheMostPieces(level: Level) throws {
        let state = takeOneOrTwo
        #expect(Set(rules.legalMoves(in: state)) == [move((5, 2), (3, 0)), move((5, 2), (3, 4))])
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            #expect(try search(state, level: level, seed: seed).move == move((5, 2), (3, 4)))
        }
    }

    /// Moving the man from (5,4) to (4,3) loses it to the white man at (3,2).
    private var hangingMove: Rules.State {
        position([
            "........", "........", "........", "..o.....",
            "........", "....x...", "........", "......x.",
        ])
    }

    @Test(arguments: [Level.medium, .hard])
    func theStrongerLevelsDoNotWalkIntoACapture(level: Level) throws {
        let state = hangingMove
        #expect(rules.legalMoves(in: state).contains(move((5, 4), (4, 3))))
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            #expect(try search(state, level: level, seed: seed).move != move((5, 4), (4, 3)))
        }
    }

    @Test(arguments: [Level.medium, .hard])
    func theStrongerLevelsCrownWhenTheyCan(level: Level) throws {
        let state = position([
            "........", "..x.....", "........", "........",
            "........", "........", "........", "o.....o.",
        ], toMove: .black)
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            let chosen = try search(state, level: level, seed: seed).move
            #expect(Rules.row(of: chosen.to) == 0)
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

    private func tally(_ strong: Level, against weak: Level, seeds: ClosedRange<UInt64>) throws -> (strong: Int, weak: Int, drawn: Int) {
        var result = (strong: 0, weak: 0, drawn: 0)
        for seed in seeds {
            for strongIsBlack in [true, false] {
                let outcome = try game(black: strongIsBlack ? strong : weak,
                                       white: strongIsBlack ? weak : strong, seed: seed)
                switch outcome {
                case .win(let side): if (side == .black) == strongIsBlack { result.strong += 1 } else { result.weak += 1 }
                default: result.drawn += 1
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
        let real = Draughts()
        #expect(real.settings(for: .hard).limits.time! <= .seconds(2))
        let clock = ContinuousClock()
        var middle = real.initialState()
        for _ in 0 ..< 12 { middle = real.applying(real.legalMoves(in: middle)[0], to: middle) }
        let endgame = position([
            "........", "..O.....", "........", "........",
            "........", "......o.", "....X...", "..x.....",
        ])
        for state in [real.initialState(), middle, endgame, doubleJump] where real.outcome(of: state) == .ongoing {
            let took = try clock.measure {
                let settings = real.settings(for: .hard)
                _ = try AlphaBetaSearch(game: real).run(state, limits: settings.limits, seed: 1)
            }
            #expect(took < .seconds(2.2))
        }
    }
}
