import Testing
@testable import SixPlusOneEngine

@Suite struct MonteCarloTests {
    let oxo = NoughtsAndCrosses(method: .monteCarlo)
    let limits = SearchLimits(nodes: 20_000)

    @Test func takesAnImmediateWinWithoutSearching() throws {
        let result = try #require(try MonteCarloSearch(game: oxo)
            .run(oxo.state("XX. OO. ..."), limits: limits, seed: 1))
        #expect(result.move == 2)
        #expect(result.nodes == 0)
        #expect(result.isProven)
    }

    @Test func findsAForcedWin() throws {
        let result = try #require(try MonteCarloSearch(game: oxo)
            .run(oxo.state("X.. .O. ..X"), limits: limits, seed: 1))
        #expect([2, 6].contains(result.move))
        #expect(result.score > 0.8)
        #expect(result.line.first == result.move)
        #expect(result.nodes == 20_000)
    }

    @Test func blocksALoss() throws {
        let result = try #require(try MonteCarloSearch(game: oxo)
            .run(oxo.state("OO. .X. ..."), limits: limits, seed: 1))
        #expect(result.move == 2)
    }

    @Test func holdsTheDraw() throws {
        let search = MonteCarloSearch(game: oxo)
        var state = oxo.initialState()
        while oxo.outcome(of: state) == .ongoing {
            let result = try #require(try search.run(state, limits: limits, seed: 5))
            state = oxo.applying(result.move, to: state)
        }
        #expect(oxo.outcome(of: state) == .draw)
    }

    /// From every winning position of a small game with repeat turns, it keeps the win.
    @Test func handlesRepeatTurns() throws {
        let nim = Nim(heaps: [1, 2, 3], bonusForEmptying: true, method: .monteCarlo)
        let search = MonteCarloSearch(game: nim)
        var memo: [Nim.State: Int] = [:]
        for state in allStates(nim)
        where nim.outcome(of: state) == .ongoing && solve(nim, state, memo: &memo) == 1 {
            let result = try #require(try search.run(state, limits: limits, seed: 1))
            let child = nim.applying(result.move, to: state)
            let kept = solve(nim, child, memo: &memo)
            #expect((child.side == state.side ? kept : -kept) == 1, "\(state) \(result.move)")
        }
    }

    @Test func repeatsWithASeed() throws {
        let search = MonteCarloSearch(game: oxo)
        let small = SearchLimits(nodes: 300)
        let first = try search.run(oxo.initialState(), limits: small, chance: 0.5, margin: 0.2, seed: 9)
        let second = try search.run(oxo.initialState(), limits: small, chance: 0.5, margin: 0.2, seed: 9)
        #expect(first == second)
    }

    @Test func randomnessWidensTheChoice() throws {
        let search = MonteCarloSearch(game: oxo)
        let moves = Set(try (0..<20).map { seed in
            try #require(try search.run(oxo.initialState(), limits: SearchLimits(nodes: 500),
                                        chance: 1, margin: 1, seed: UInt64(seed))).move
        })
        #expect(moves.count > 4)
    }

    @Test func triesEveryMoveHoweverTightTheLimit() throws {
        let result = try #require(try MonteCarloSearch(game: oxo)
            .run(oxo.initialState(), limits: SearchLimits(nodes: 1), seed: 1))
        #expect(result.nodes == 9)
    }

    @Test func stopsAtTheTimeLimit() throws {
        let search = MonteCarloSearch(game: Endless(), playoutLimit: 20)
        let clock = ContinuousClock()
        let taken = try clock.measure {
            _ = try search.run(0, limits: SearchLimits(time: .milliseconds(100)), seed: 1)
        }
        #expect(taken >= .milliseconds(100))
        #expect(taken < .seconds(2))
    }

    @Test func stopsSomewhereWithNoLimits() throws {
        let result = try #require(try MonteCarloSearch(game: Endless(), playoutLimit: 5)
            .run(0, limits: SearchLimits(), seed: 1))
        #expect(result.nodes == 10_000)
        #expect(result.score == 0.5)
    }

    @Test func usesThePlayoutPolicy() throws {
        // A policy that always takes the lowest free cell makes every playout the same.
        let search = MonteCarloSearch(game: oxo, policy: { _, moves, _ in moves[0] })
        let first = try search.run(oxo.initialState(), limits: SearchLimits(nodes: 9), seed: 1)
        let second = try search.run(oxo.initialState(), limits: SearchLimits(nodes: 9), seed: 1)
        #expect(first == second)
        let result = try #require(first)
        #expect([0, 0.5, 1].contains(result.score))
    }

    @Test func aGameThatIsOverHasNoMove() throws {
        #expect(try MonteCarloSearch(game: oxo).run(oxo.state("XXX OO. ..."), limits: limits, seed: 1) == nil)
    }

    @Test func cancelsCleanly() async throws {
        let search = MonteCarloSearch(game: Endless(), playoutLimit: 20)
        let task = Task { try await search.search(0, limits: SearchLimits(nodes: .max), seed: 1) }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
