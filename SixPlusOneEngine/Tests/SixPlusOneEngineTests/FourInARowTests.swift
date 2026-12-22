import Foundation
import Testing
@testable import SixPlusOneEngine

struct FourInARowTests {
    let rules = FourInARow(hardTime: .milliseconds(100))

    /// A position drawn top row first: X is black, O is white, . is empty.
    private func position(_ rows: [String]) -> FourInARow.State {
        var state = FourInARow.State()
        for (index, line) in rows.enumerated() {
            let row = rows.count - 1 - index
            for (column, character) in line.enumerated() {
                let bit = FourInARow.bit(column: column, row: row)
                if character == "X" { state.black |= bit }
                if character == "O" { state.white |= bit }
            }
        }
        return state
    }

    private func play(_ columns: [Int]) -> FourInARow.State {
        columns.reduce(rules.initialState()) { rules.applying($1, to: $0) }
    }

    // MARK: - Rules

    @Test func startsEmptyWithBlackToMoveAndSevenMovesCentreFirst() {
        let state = rules.initialState()
        #expect(rules.sideToMove(in: state) == .black)
        #expect(rules.legalMoves(in: state) == [3, 2, 4, 1, 5, 0, 6])
        #expect(rules.outcome(of: state) == .ongoing)
    }

    @Test func piecesFallToTheLowestEmptySpaceAndSidesAlternate() {
        let state = play([2, 2, 2])
        #expect(state.piece(at: .init(column: 2, row: 0)) == .black)
        #expect(state.piece(at: .init(column: 2, row: 1)) == .white)
        #expect(state.piece(at: .init(column: 2, row: 2)) == .black)
        #expect(state.piece(at: .init(column: 2, row: 3)) == nil)
        #expect(state.height(of: 2) == 3)
        #expect(rules.landing(in: 2, of: state) == 3)
        #expect(rules.sideToMove(in: state) == .white)
    }

    @Test func aFullColumnCannotBePlayed() {
        let state = play([0, 0, 0, 0, 0, 0])
        #expect(rules.landing(in: 0, of: state) == nil)
        #expect(rules.legalMoves(in: state) == [3, 2, 4, 1, 5, 6])
    }

    @Test func fourAcrossWins() {
        let state = play([0, 0, 1, 1, 2, 2, 3])
        #expect(rules.outcome(of: state) == .win(.black))
        #expect(rules.legalMoves(in: state).isEmpty)
        #expect(Set(rules.winningCells(in: state)) == Set((0...3).map { .init(column: $0, row: 0) }))
    }

    @Test func fourUpWinsForWhiteToo() {
        let state = play([0, 1, 0, 1, 0, 1, 6, 1])
        #expect(rules.outcome(of: state) == .win(.white))
    }

    @Test func fourOnTheRisingDiagonalWins() {
        let state = position([
            "...X...",
            "..XO...",
            ".XOO...",
            "XOXO...",
        ])
        #expect(rules.outcome(of: state) == .win(.black))
        #expect(rules.winningCells(in: state).count == 4)
    }

    @Test func fourOnTheFallingDiagonalWins() {
        let state = position([
            "X......",
            "OX.....",
            "OOX....",
            "XOOX...",
        ])
        #expect(rules.outcome(of: state) == .win(.black))
    }

    @Test func threeInALineIsNotAWin() {
        let state = play([0, 0, 1, 1, 2])
        #expect(rules.outcome(of: state) == .ongoing)
    }

    @Test func aLineDoesNotWrapFromOneColumnToTheNext() {
        // Two at the top of one column and two at the bottom of the next.
        let up = position([
            "X......",
            "X......",
            ".......",
            ".......",
            ".X.....",
            ".X.....",
        ])
        #expect(rules.outcome(of: up) == .ongoing)
        // Three along the top row ending at the edge, and one starting the row above.
        let across = position([
            ".......",
            ".......",
            ".......",
            ".......",
            ".......",
            "....XXX",
        ])
        #expect(rules.outcome(of: across) == .ongoing)
        let diagonal = position([
            ".....XX",
            "....X..",
            "...X...",
            ".......",
            ".......",
            ".......",
        ])
        #expect(rules.outcome(of: diagonal) == .ongoing)
    }

    @Test func fiveInALineLightsAllFive() {
        let state = position([
            "...O...",
            "XXXXXO.",
        ])
        #expect(rules.outcome(of: state) == .win(.black))
        #expect(rules.winningCells(in: state).count == 5)
    }

    @Test func aFullBoardWithNoLineIsADraw() {
        // A full board that never makes a line of four.
        let columns = [6, 4, 6, 2, 3, 0, 0, 2, 1, 6, 6, 2, 4, 6, 4, 5, 3, 6, 1, 5, 1, 3, 0, 5, 2, 1,
                       2, 0, 2, 3, 5, 4, 1, 1, 4, 3, 5, 4, 3, 5, 0, 0]
        var state = rules.initialState()
        for column in columns {
            #expect(rules.outcome(of: state) == .ongoing)
            state = rules.applying(column, to: state)
        }
        #expect(state.count == 42)
        #expect(rules.outcome(of: state) == .draw)
        #expect(rules.legalMoves(in: state).isEmpty)
        #expect(rules.winningCells(in: state).isEmpty)
    }

    @Test func aPositionSurvivesSavingAndMatchesTheSameOneReached() throws {
        let state = play([3, 3, 4, 2])
        let decoded = try JSONDecoder().decode(FourInARow.State.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
        #expect(play([4, 2, 3, 3]) == state)
    }

    @Test func evaluationIsTheNegationForTheOtherSide() {
        for columns in [[], [3], [3, 3, 2], [0, 1, 2, 3, 4, 5]] {
            let state = play(columns)
            #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
        }
    }

    @Test func evaluationFavoursTheCentreAndLongerLines() {
        let centre = play([3])
        let edge = play([0])
        #expect(rules.evaluate(centre, for: .black) > rules.evaluate(edge, for: .black))
        let open = position([
            ".......",
            ".......",
            ".......",
            ".......",
            ".......",
            "..XX.OO",
        ])
        let single = position([
            ".......",
            ".......",
            ".......",
            ".......",
            ".......",
            "..X..OO",
        ])
        #expect(rules.evaluate(open, for: .black) > rules.evaluate(single, for: .black))
    }

    // MARK: - The computer

    private func move(_ state: FourInARow.State, level: Level, seed: UInt64 = 1) throws -> SearchResult<Int> {
        let settings = rules.settings(for: level)
        let result = try AlphaBetaSearch(game: rules).run(
            state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        return try #require(result)
    }

    @Test(arguments: Level.allCases)
    func everyLevelTakesAWinAtOnce(level: Level) throws {
        let state = position([
            ".......",
            ".......",
            ".......",
            ".......",
            "OO.....",
            "XXX.O..",
        ])
        for seed in 1...20 as ClosedRange<UInt64> {
            #expect(try move(state, level: level, seed: seed).move == 3)
        }
    }

    @Test(arguments: Level.allCases)
    func everyLevelBlocksAnImmediateLoss(level: Level) throws {
        // White to move, and black threatens the bottom row at column 4.
        let state = position([
            ".......",
            ".......",
            ".......",
            ".......",
            ".O.....",
            "XXX.O..",
        ])
        #expect(rules.sideToMove(in: state) == .white)
        for seed in 1...20 as ClosedRange<UInt64> {
            #expect(try move(state, level: level, seed: seed).move == 3)
        }
    }

    @Test func hardMakesTheMoveThatCannotBeStopped() throws {
        // Playing column 4 gives an open three, with both ends playable.
        let state = position([
            ".......",
            ".......",
            ".......",
            ".......",
            ".......",
            "O.XX..O",
        ])
        let result = try move(state, level: .hard)
        #expect(result.move == 4)
        #expect(result.score > Double(AlphaBetaSearch<FourInARow>.forcedScore))
    }

    @Test(arguments: Level.allCases)
    func theComputerOnlyEverPlaysLegalMoves(level: Level) throws {
        for seed in 1...3 as ClosedRange<UInt64> {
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

    /// Plays a whole game, `first` being black. Returns who won.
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

    @Test func hardBeatsEasyOverManySeededGames() throws {
        var hard = 0
        var easy = 0
        for seed in 1...10 as ClosedRange<UInt64> {
            switch try game(black: .hard, white: .easy, seed: seed) {
            case .win(.black): hard += 1
            case .win(.white): easy += 1
            default: break
            }
            switch try game(black: .easy, white: .hard, seed: seed) {
            case .win(.white): hard += 1
            case .win(.black): easy += 1
            default: break
            }
        }
        // Hard thinks for a set time, so a busy machine can cost it a game or two.
        #expect(hard >= 16)
        #expect(easy <= 3)
    }

    @Test func mediumBeatsEasyMostOfTheTime() throws {
        var medium = 0
        var easy = 0
        for seed in 1...10 as ClosedRange<UInt64> {
            switch try game(black: .medium, white: .easy, seed: seed) {
            case .win(.black): medium += 1
            case .win(.white): easy += 1
            default: break
            }
            switch try game(black: .easy, white: .medium, seed: seed) {
            case .win(.white): medium += 1
            case .win(.black): easy += 1
            default: break
            }
        }
        #expect(medium >= 14)
        #expect(medium > easy * 3)
    }

    @Test func aSeededGameRepeatsExactly() throws {
        #expect(try game(black: .easy, white: .medium, seed: 7) == game(black: .easy, white: .medium, seed: 7))
        let first = try move(play([3, 3]), level: .easy, seed: 5)
        #expect(try move(play([3, 3]), level: .easy, seed: 5).move == first.move)
    }

    @Test func hardAnswersWithinTwoSeconds() throws {
        let real = FourInARow()
        #expect(real.settings(for: .hard).limits.time! <= .seconds(2))
        let clock = ContinuousClock()
        let took = try clock.measure {
            let settings = real.settings(for: .hard)
            _ = try AlphaBetaSearch(game: real).run(
                play([3, 3, 4]), limits: settings.limits, seed: 1)
        }
        #expect(took < .seconds(2.2))
    }
}
