import Foundation
import Testing
@testable import SixPlusOneEngine

struct MancalaTests {
    typealias Rules = Mancala
    let rules = Mancala(hardTime: .milliseconds(100))

    /// Black's six pits, black's store, white's six pits, white's store.
    private func position(_ counts: [Int], toMove: Side = .black) -> Rules.State {
        Rules.State(counts: counts, toMove: toMove)
    }

    // MARK: - Start

    @Test func startsWithFourSeedsInEveryPitAndNothingInTheStores() {
        let state = rules.initialState()
        #expect(state.counts == [4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0])
        #expect(state.counts.reduce(0, +) == 48)
        #expect(rules.sideToMove(in: state) == .black)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(rules.legalMoves(in: state).sorted() == [0, 1, 2, 3, 4, 5])
    }

    // MARK: - Sowing

    @Test func seedsAreSownOneAtATimeAlongYourSide() {
        // Pit 0 has four seeds: they fall in pits 1, 2, 3 and 4.
        let next = rules.applying(0, to: rules.initialState())
        #expect(next.counts == [0, 5, 5, 5, 5, 4, 0, 4, 4, 4, 4, 4, 4, 0])
        #expect(next.toMove == .white)
        #expect(next.note == .none)
    }

    @Test func sowingGoesOnIntoYourStoreAndThenYourOpponentsPits() {
        // Pit 5 has four: the store, then white's first three pits.
        let next = rules.applying(5, to: rules.initialState())
        #expect(next.counts == [4, 4, 4, 4, 4, 0, 1, 5, 5, 5, 4, 4, 4, 0])
        #expect(next.toMove == .white)
    }

    @Test func whiteSowsTheSameWayRoundTheOtherEnd() {
        let state = position([4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0], toMove: .white)
        // White's pit 5 has four: white's store, then black's first three pits.
        let next = rules.applying(5, to: state)
        #expect(next.counts == [5, 5, 5, 4, 4, 4, 0, 4, 4, 4, 4, 4, 0, 1])
        #expect(next.toMove == .black)
    }

    @Test func yourOpponentsStoreIsSkipped() {
        // Nine seeds from black's pit 5: store, six white pits, then back to black's pits 0 and 1.
        var counts = [0, 1, 0, 0, 0, 9, 0, 1, 1, 1, 1, 1, 1, 5]
        var next = rules.applying(5, to: position(counts))
        #expect(next.count(at: 13) == 5)
        #expect(next.count(at: 6) == 1)
        #expect(next.counts[0...1] == [1, 2])
        #expect(next.counts[7...12] == [2, 2, 2, 2, 2, 2])
        // And the same for white, skipping black's store.
        counts = [1, 1, 1, 1, 1, 1, 5, 0, 1, 0, 0, 0, 9, 0]
        next = rules.applying(5, to: position(counts, toMove: .white))
        #expect(next.count(at: 6) == 5)
        #expect(next.count(at: 13) == 1)
        #expect(next.counts[7...8] == [1, 2])
    }

    @Test func aPitIsEmptiedBeforeItsSeedsAreSown() {
        let next = rules.applying(2, to: rules.initialState())
        #expect(next.pit(2, of: .black) == 0)
    }

    @Test func aLongSowingGoesAllTheWayRoundAndPassesTheEmptiedPit() {
        // Thirteen seeds reach every hole once, including the pit they came from.
        let counts = [13, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0]
        let next = rules.applying(0, to: position(counts))
        #expect(next.count(at: 13) == 0)
        // The last seed landed in the empty pit it came from: it captures what is across.
        #expect(next.count(at: 0) == 0)
        #expect(next.count(at: 12) == 0)
        #expect(next.count(at: 6) == 1 + 3)
        #expect(next.note == .capture(3))
    }

    // MARK: - Another turn

    @Test func aLastSeedInYourStoreGivesAnotherTurn() {
        // Pit 2 has four: pits 3, 4, 5 and the store.
        let next = rules.applying(2, to: rules.initialState())
        #expect(next.count(at: 6) == 1)
        #expect(next.toMove == .black)
        #expect(next.note == .goAgain)
        #expect(rules.sideToMove(in: next) == .black)
    }

    @Test func aWhitePitCanGiveAnotherTurnToo() {
        let state = position([4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0], toMove: .white)
        let next = rules.applying(2, to: state)
        #expect(next.count(at: 13) == 1)
        #expect(next.toMove == .white)
    }

    @Test func aMoveThatLeavesTheStoreOnlyWithTheLastSeedElsewhereDoesNotGoAgain() {
        // Five seeds from pit 2 pass through the store and end on white's side.
        let counts = [0, 0, 5, 0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0]
        let next = rules.applying(2, to: position(counts))
        #expect(next.toMove == .white)
    }

    @Test func movesThatGoAgainAreOfferedFirst() {
        let moves = rules.legalMoves(in: rules.initialState())
        // Pit 2 is the only one with the right count at the start.
        #expect(moves.first == 2)
        #expect(Set(moves).count == moves.count)
        #expect(moves == rules.legalMoves(in: rules.initialState()))
    }

    // MARK: - Capture

    @Test func aLastSeedInAnEmptyPitOfYoursTakesTheSeedsAcross() {
        // Pit 0 has one seed and pit 1 is empty. Across from pit 1 is white's pit 4, with five.
        let counts = [1, 0, 2, 0, 0, 1, 0, 3, 3, 3, 3, 5, 3, 0]
        let next = rules.applying(0, to: position(counts))
        #expect(next.count(at: 1) == 0)
        #expect(next.count(at: 11) == 0)
        #expect(next.count(at: 6) == 6)
        #expect(next.note == .capture(6))
        #expect(next.toMove == .white)
    }

    @Test func whiteCapturesInTheSameWay() {
        // White's pit 0 is hole 7; across from white's pit 1 (hole 8) is black's pit 4 (hole 4).
        let counts = [3, 3, 3, 3, 5, 3, 0, 1, 0, 2, 0, 0, 1, 0]
        let next = rules.applying(0, to: position(counts, toMove: .white))
        #expect(next.count(at: 8) == 0)
        #expect(next.count(at: 4) == 0)
        #expect(next.count(at: 13) == 6)
        #expect(next.note == .capture(6))
    }

    @Test func thereIsNoCaptureWhenTheSeedsAcrossAreNone() {
        let counts = [1, 0, 2, 0, 0, 1, 0, 3, 3, 3, 3, 0, 3, 0]
        let next = rules.applying(0, to: position(counts))
        #expect(next.count(at: 1) == 1)
        #expect(next.count(at: 6) == 0)
        #expect(next.note == .none)
    }

    @Test func thereIsNoCaptureWhenTheLastPitAlreadyHasSeeds() {
        let counts = [1, 2, 2, 0, 0, 1, 0, 3, 3, 3, 3, 5, 3, 0]
        let next = rules.applying(0, to: position(counts))
        #expect(next.count(at: 1) == 3)
        #expect(next.count(at: 11) == 5)
        #expect(next.count(at: 6) == 0)
    }

    @Test func thereIsNoCaptureWhenTheLastSeedLandsOnYourOpponentsSide() {
        // Pit 5 has two: the store, then white's pit 0, which is empty.
        let counts = [1, 0, 0, 0, 0, 2, 0, 0, 3, 3, 3, 5, 3, 0]
        let next = rules.applying(5, to: position(counts))
        #expect(next.count(at: 7) == 1)
        #expect(next.count(at: 6) == 1)
        #expect(next.note == .none)
    }

    // MARK: - End

    @Test func whenASideEmptiesTheOtherPlayerSweepsTheirSeedsIntoTheirOwnStore() throws {
        // Black's last seed goes to the store. White still has two seeds on their side.
        let counts = [0, 0, 0, 0, 0, 1, 20, 2, 0, 0, 0, 0, 0, 25]
        let next = rules.applying(5, to: position(counts))
        #expect(next.counts == [0, 0, 0, 0, 0, 0, 21, 0, 0, 0, 0, 0, 0, 27])
        #expect(rules.outcome(of: next) == .win(.white))
        #expect(rules.legalMoves(in: next).isEmpty)
    }

    @Test func theSideThatRunsOutFirstDoesNotHaveToBeTheOneThatMovedLast() {
        // White plays its only seed into the store; black still has seeds, so black sweeps.
        let counts = [3, 0, 0, 0, 0, 0, 10, 0, 0, 0, 0, 0, 1, 34]
        let next = rules.applying(5, to: position(counts, toMove: .white))
        #expect(next.count(at: 13) == 35)
        #expect(next.count(at: 6) == 13)
        #expect(rules.outcome(of: next) == .win(.white))
    }

    @Test func theMostSeedsInTheStoreWins() {
        let counts = [0, 0, 0, 0, 0, 1, 25, 3, 0, 0, 0, 0, 0, 19]
        let next = rules.applying(5, to: position(counts))
        #expect(rules.outcome(of: next) == .win(.black))
    }

    @Test func twentyFourEachIsADraw() {
        let counts = [0, 0, 0, 0, 0, 1, 23, 1, 0, 0, 0, 0, 0, 23]
        let next = rules.applying(5, to: position(counts))
        #expect(next.count(at: 6) == 24)
        #expect(next.count(at: 13) == 24)
        #expect(rules.outcome(of: next) == .draw)
    }

    @Test func aCaptureThatEmptiesASideEndsTheGame() {
        // Black's only seed captures white's only seeds.
        let counts = [0, 0, 0, 1, 0, 0, 19, 0, 7, 0, 0, 0, 0, 21]
        let next = rules.applying(3, to: position(counts))
        #expect(next.counts == [0, 0, 0, 0, 0, 0, 27, 0, 0, 0, 0, 0, 0, 21])
        #expect(rules.outcome(of: next) == .win(.black))
    }

    @Test func everyGameEndsWithAllFortyEightSeedsInTheStores() {
        var generator = SeededGenerator(seed: 11)
        for _ in 0..<200 {
            var state = rules.initialState()
            var moves = 0
            while rules.outcome(of: state) == .ongoing {
                #expect(state.counts.reduce(0, +) == Rules.seedCount)
                let legal = rules.legalMoves(in: state)
                #expect(!legal.isEmpty)
                state = rules.applying(legal[generator.index(below: legal.count)], to: state)
                moves += 1
                #expect(moves < 500)
            }
            #expect(state.store(of: .black) + state.store(of: .white) == Rules.seedCount)
            #expect(rules.legalMoves(in: state).isEmpty)
        }
    }

    @Test func onlyPitsWithSeedsAreLegal() {
        let counts = [0, 2, 0, 0, 0, 3, 5, 1, 1, 1, 1, 1, 1, 0]
        #expect(rules.legalMoves(in: position(counts)).sorted() == [1, 5])
    }

    // MARK: - What the board shows

    @Test func theStagesOfAMoveShowEachSeedFallingAndEndWithTheResult() {
        let state = rules.initialState()
        let frames = rules.frames(of: 0, from: state)
        // One for lifting the seeds and one for each of the four.
        #expect(frames.count == 5)
        #expect(frames[0].counts[0] == 0)
        #expect(frames[0].touched == 0)
        #expect(frames.map(\.touched) == [0, 1, 2, 3, 4])
        #expect(frames.last?.counts == rules.applying(0, to: state).counts)
    }

    @Test func aCaptureMarksThePitBeforeItsSeedsMove() throws {
        let counts = [1, 0, 2, 0, 0, 1, 0, 3, 3, 3, 3, 5, 3, 0]
        let frames = rules.frames(of: 0, from: position(counts))
        // Lift, drop, ring the pit across, then take both into the store.
        #expect(frames.count == 4)
        #expect(frames[2].marked == 11)
        #expect(frames[2].counts[11] == 5)
        #expect(frames[3].marked == nil)
        #expect(frames[3].counts[6] == 6)
    }

    @Test func theLastStageIsAlwaysTheResultOfTheMove() {
        var generator = SeededGenerator(seed: 5)
        for _ in 0..<50 {
            var state = rules.initialState()
            while rules.outcome(of: state) == .ongoing {
                let legal = rules.legalMoves(in: state)
                let move = legal[generator.index(below: legal.count)]
                let next = rules.applying(move, to: state)
                #expect(rules.frames(of: move, from: state).last?.counts == next.counts)
                state = next
            }
        }
    }

    @Test func aSavedGameComesBackAsTheSamePosition() throws {
        let state = rules.applying(2, to: rules.initialState())
        let data = try JSONEncoder().encode(state)
        let back = try JSONDecoder().decode(Rules.State.self, from: data)
        #expect(back == state)
        #expect(back.note == .goAgain)
    }

    @Test func whatTheLastMoveDidIsNotPartOfThePosition() {
        let a = position([4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0])
        var b = a
        b.note = .goAgain
        #expect(a == b)
        #expect(a.hashValue == b.hashValue)
    }

    @Test func theEvaluationIsTheNegationForTheOtherSide() {
        var generator = SeededGenerator(seed: 9)
        var state = rules.initialState()
        while rules.outcome(of: state) == .ongoing {
            #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
            let legal = rules.legalMoves(in: state)
            state = rules.applying(legal[generator.index(below: legal.count)], to: state)
        }
        #expect(rules.evaluate(rules.initialState(), for: .black) == -rules.evaluate(rules.initialState(), for: .white))
    }

    // MARK: - The computer

    private func move(_ state: Rules.State, level: Level, seed: UInt64 = 1) throws -> SearchResult<Int> {
        let settings = rules.settings(for: level)
        let result = try AlphaBetaSearch(game: rules).run(
            state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        return try #require(result)
    }

    @Test(arguments: Level.allCases)
    func everyLevelPlaysTheCaptureThatWinsTheGame(level: Level) throws {
        // Pit 3 captures the seven across and wins. Pit 0 wins nothing.
        let counts = [1, 0, 0, 1, 0, 0, 19, 0, 7, 0, 0, 0, 0, 20]
        for seed in 1...20 as ClosedRange<UInt64> {
            #expect(try move(position(counts), level: level, seed: seed).move == 3)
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
        let result = try tally(.medium, against: .easy, seeds: 1...10)
        #expect(result.strong >= 15)
        #expect(result.strong > result.weak * 3)
    }

    @Test func aSeededGameRepeatsExactly() throws {
        #expect(try game(black: .easy, white: .medium, seed: 7) == game(black: .easy, white: .medium, seed: 7))
        let first = try move(rules.initialState(), level: .easy, seed: 5)
        #expect(try move(rules.initialState(), level: .easy, seed: 5).move == first.move)
    }

    @Test func hardAnswersWithinTwoSeconds() throws {
        let real = Mancala()
        #expect(real.settings(for: .hard).limits.time! <= .seconds(2))
        let clock = ContinuousClock()
        let mid = [2, 0, 3].reduce(real.initialState()) { real.applying($1, to: $0) }
        for state in [real.initialState(), mid] {
            let took = try clock.measure {
                let settings = real.settings(for: .hard)
                _ = try AlphaBetaSearch(game: real).run(state, limits: settings.limits, seed: 1)
            }
            #expect(took < .seconds(2.2))
        }
    }
}
