import Foundation
import Testing
@testable import SixPlusOneEngine

struct DotsAndBoxesTests {
    typealias Rules = DotsAndBoxes
    let rules = DotsAndBoxes(hardTime: .milliseconds(100))

    private func across(_ row: Int, _ column: Int) -> Int { Rules.across(row: row, column: column) }
    private func down(_ row: Int, _ column: Int) -> Int { Rules.down(row: row, column: column) }

    private func play(_ lines: [Int]) -> Rules.State {
        lines.reduce(rules.initialState()) { rules.applying($1, to: $0) }
    }

    /// Every line drawn except `open`, with `black` and `white` owning that many boxes.
    /// The boxes that can still be completed by `open` are left unowned.
    private func nearlyDone(open: [Int], black: Int, white: Int, toMove: Side = .black) -> Rules.State {
        var state = Rules.State(lines: ((1 << 60) - 1) & ~open.reduce(0) { $0 | 1 << UInt64($1) }, toMove: toMove)
        let unowned = Set(open.flatMap { Rules.boxes(beside: $0) })
        var blacks = black, whites = white
        for box in 0..<Rules.boxCount where !unowned.contains(box) {
            if blacks > 0 { state.black |= 1 << UInt32(box); blacks -= 1 }
            else if whites > 0 { state.white |= 1 << UInt32(box); whites -= 1 }
        }
        return state
    }

    // MARK: - Layout

    @Test func theBoardHasSixtyLinesAndTwentyFiveBoxes() {
        #expect(Rules.lineCount == 60)
        #expect(Rules.boxCount == 25)
        var seen = Set<Int>()
        for line in 0..<60 {
            let ends = Rules.ends(of: line)
            let dots = Rules.dots
            for end in [ends.from, ends.to] {
                #expect((0..<dots).contains(end.row) && (0..<dots).contains(end.column))
            }
            // Neighbouring dots, across or up and down.
            #expect(abs(ends.to.row - ends.from.row) + abs(ends.to.column - ends.from.column) == 1)
            seen.insert(ends.from.row * 100 + ends.from.column * 10 + (Rules.isAcross(line) ? 1 : 2))
        }
        #expect(seen.count == 60)
    }

    @Test func everyBoxHasFourSidesAndEdgeLinesBorderOneBox() {
        for box in 0..<25 {
            #expect(Set(Rules.sides(of: box)).count == 4)
            for line in Rules.sides(of: box) { #expect(Rules.boxes(beside: line).contains(box)) }
        }
        let edge = (0..<60).filter { Rules.boxes(beside: $0).count == 1 }
        #expect(edge.count == 20)
        #expect((0..<60).allSatisfy { (1...2).contains(Rules.boxes(beside: $0).count) })
    }

    // MARK: - Rules

    @Test func startsEmptyWithBlackToMoveAndEveryLineOpen() {
        let state = rules.initialState()
        #expect(rules.sideToMove(in: state) == .black)
        #expect(rules.legalMoves(in: state).sorted() == Array(0..<60))
        #expect(rules.outcome(of: state) == .ongoing)
    }

    @Test func aLineThatCompletesNothingPassesTheTurn() {
        let state = rules.applying(across(0, 0), to: rules.initialState())
        #expect(rules.sideToMove(in: state) == .white)
        #expect(!state.isGoingAgain)
        #expect(state.isDrawn(across(0, 0)))
        #expect(!rules.legalMoves(in: state).contains(across(0, 0)))
        #expect(rules.legalMoves(in: state).count == 59)
    }

    @Test func completingABoxClaimsItAndGoesAgain() {
        // Black draws three sides of box 0 with white's moves elsewhere, then the fourth.
        var state = play([across(0, 0), across(4, 4), down(0, 0), across(4, 3), across(1, 0)])
        #expect(rules.sideToMove(in: state) == .white)
        state = rules.applying(across(2, 0), to: state) // white, elsewhere
        let before = state
        #expect(rules.completed(by: down(0, 1), in: before) == [0])
        state = rules.applying(down(0, 1), to: before)
        #expect(state.owner(of: 0) == .black)
        #expect(state.boxes(of: .black) == 1)
        #expect(rules.sideToMove(in: state) == .black)
        #expect(state.isGoingAgain)
    }

    @Test func oneLineCanCompleteTwoBoxes() {
        // Boxes 0 and 1 share down(0, 1). Draw their other six sides.
        let others = [across(0, 0), across(1, 0), down(0, 0), across(0, 1), across(1, 1), down(0, 2)]
        var state = rules.initialState()
        for line in others { state.lines |= 1 << UInt64(line) }
        #expect(Set(rules.completed(by: down(0, 1), in: state)) == [0, 1])
        let next = rules.applying(down(0, 1), to: state)
        #expect(next.boxes(of: .black) == 2)
        #expect(rules.sideToMove(in: next) == .black)
    }

    @Test func aBoxIsClaimedByWhoeverDrawsItsLastSideEvenIfTheyDidNotStartIt() {
        var state = Rules.State(toMove: .white)
        for line in [across(0, 0), across(1, 0), down(0, 0)] { state.lines |= 1 << UInt64(line) }
        state = rules.applying(down(0, 1), to: state)
        #expect(state.owner(of: 0) == .white)
        #expect(state.owner(of: 1) == nil)
    }

    @Test func theGameEndsWhenEveryLineIsDrawnAndMoreBoxesWins() {
        let blackWins = nearlyDone(open: [down(4, 5)], black: 12, white: 12)
        #expect(rules.outcome(of: blackWins) == .ongoing)
        let done = rules.applying(down(4, 5), to: blackWins)
        #expect(rules.outcome(of: done) == .win(.black))
        #expect(rules.legalMoves(in: done).isEmpty)

        let whiteWins = rules.applying(down(4, 5), to: nearlyDone(open: [down(4, 5)], black: 12, white: 12, toMove: .white))
        #expect(rules.outcome(of: whiteWins) == .win(.white))
    }

    @Test func thereAreNoDrawsWithTwentyFiveBoxes() {
        var generator = SeededGenerator(seed: 3)
        for _ in 0..<30 {
            var state = rules.initialState()
            while rules.outcome(of: state) == .ongoing {
                let moves = rules.legalMoves(in: state)
                state = rules.applying(moves[generator.index(below: moves.count)], to: state)
            }
            #expect(state.boxes(of: .black) + state.boxes(of: .white) == 25)
            if case .win = rules.outcome(of: state) {} else { Issue.record("A full board was not won") }
        }
    }

    @Test func movesComeInTheSameOrderEveryTimeAndTheBoxesComeFirst() {
        let state = play([across(0, 0), across(5, 4), down(0, 0), across(5, 3)])
        let moves = rules.legalMoves(in: state)
        #expect(moves == rules.legalMoves(in: state))
        #expect(Set(moves).count == moves.count)
        // Box 0 has three sides; its last line is offered before any other.
        let threeSided = play([across(0, 0), across(5, 4), down(0, 0), across(5, 3), across(1, 0)])
        #expect(rules.legalMoves(in: threeSided).first == down(0, 1))
        // Lines that make a third side come last.
        let twoSided = play([across(0, 0), across(5, 4), down(0, 0), across(5, 3)])
        let order = rules.legalMoves(in: twoSided)
        let giving = [across(1, 0), down(0, 1)]
        #expect(Array(order.suffix(2)).sorted() == giving.sorted())
    }

    @Test func aStateSurvivesBeingSavedAndOnlyTheLinesAndBoxesMakeAPosition() throws {
        let state = play([across(0, 0), down(0, 0), across(1, 0), across(2, 2)])
        let decoded = try JSONDecoder().decode(Rules.State.self, from: JSONEncoder().encode(state))
        #expect(decoded == state)
        #expect(decoded.lines == state.lines)

        var again = state
        again.isGoingAgain.toggle()
        #expect(again == state)
        #expect(again.hashValue == state.hashValue)
    }

    @Test func theSameLinesInAnotherOrderAreTheSamePosition() {
        let a = play([across(0, 0), across(5, 0), across(0, 1)])
        let b = play([across(0, 1), across(5, 0), across(0, 0)])
        #expect(a == b)
    }

    @Test func theEvaluationIsTheNegationForTheOtherSide() {
        let states = [rules.initialState(),
                      play([across(0, 0), down(0, 0), across(1, 0)]),
                      play([across(0, 0), down(0, 0), across(1, 0), across(4, 4), down(0, 1)])]
        for state in states {
            #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
        }
        let ahead = nearlyDone(open: [down(4, 5)], black: 14, white: 10)
        #expect(rules.evaluate(ahead, for: .black) > 0)
        #expect(rules.evaluate(ahead, for: .white) < 0)
    }

    // MARK: - The computer

    private func move(_ state: Rules.State, level: Level, seed: UInt64 = 1) throws -> SearchResult<Int> {
        let settings = rules.settings(for: level)
        let result = try AlphaBetaSearch(game: rules).run(
            state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        return try #require(result)
    }

    @Test(arguments: Level.allCases)
    func everyLevelTakesTheBoxThatWinsTheGame(level: Level) throws {
        // Black has 12 to white's 11. The line at the corner takes a 13th box and the game.
        // Playing either of box 0's open sides first would hand white the rest.
        let box0 = [across(0, 0), down(0, 0)]
        let state = nearlyDone(open: [down(4, 5)] + box0, black: 12, white: 11)
        for seed in 1...20 as ClosedRange<UInt64> {
            #expect(try move(state, level: level, seed: seed).move == down(4, 5))
        }
    }

    @Test(arguments: [Level.medium, .hard])
    func strongerLevelsNeverGiveABoxWhileThereIsASafeLine(level: Level) throws {
        // Box 0 has two sides. Its other two lines would give it away.
        let state = play([across(0, 0), across(5, 4), down(0, 0), across(5, 3)])
        let giving = [across(1, 0), down(0, 1)]
        for seed in 1...10 as ClosedRange<UInt64> {
            let chosen = try move(state, level: level, seed: seed).move
            #expect(!giving.contains(chosen))
        }
    }

    @Test(arguments: [Level.medium, .hard])
    func strongerLevelsTakeAFreeBox(level: Level) throws {
        let state = play([across(0, 0), across(5, 4), down(0, 0), across(5, 3), across(1, 0)])
        #expect(rules.sideToMove(in: state) == .white)
        for seed in 1...10 as ClosedRange<UInt64> {
            #expect(try move(state, level: level, seed: seed).move == down(0, 1))
        }
    }

    @Test(arguments: Level.allCases)
    func theComputerOnlyEverPlaysLegalMoves(level: Level) throws {
        for seed in 1...2 as ClosedRange<UInt64> {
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

    /// Plays a whole game, `black` moving first. Returns who won.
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
        let result = try tally(.hard, against: .easy, seeds: 1...10)
        #expect(result.strong >= 18)
        #expect(result.weak <= 2)
    }

    @Test func mediumBeatsEasyMostOfTheTime() throws {
        let result = try tally(.medium, against: .easy, seeds: 1...4)
        #expect(result.strong >= 6)
        #expect(result.strong > result.weak * 3)
    }

    @Test func aSeededGameRepeatsExactly() throws {
        #expect(try game(black: .easy, white: .medium, seed: 7) == game(black: .easy, white: .medium, seed: 7))
        let state = play([across(0, 0), down(0, 0)])
        let first = try move(state, level: .easy, seed: 5)
        #expect(try move(state, level: .easy, seed: 5).move == first.move)
    }

    @Test func hardAnswersWithinTwoSeconds() throws {
        let real = DotsAndBoxes()
        #expect(real.settings(for: .hard).limits.time! <= .seconds(2))
        let clock = ContinuousClock()
        for lines in [[], [across(0, 0), down(2, 2), across(3, 3)]] {
            let took = try clock.measure {
                let settings = real.settings(for: .hard)
                _ = try AlphaBetaSearch(game: real).run(
                    lines.reduce(real.initialState()) { real.applying($1, to: $0) },
                    limits: settings.limits, seed: 1)
            }
            #expect(took < .seconds(2.2))
        }
    }
}
