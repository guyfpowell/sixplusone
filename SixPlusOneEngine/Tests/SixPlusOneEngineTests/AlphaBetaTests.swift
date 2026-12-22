import Testing
@testable import SixPlusOneEngine

private func sign(_ score: Double) -> Int {
    score > 900_000 ? 1 : score < -900_000 ? -1 : 0
}

@Suite struct AlphaBetaTests {
    let oxo = NoughtsAndCrosses()

    @Test func takesAnImmediateWin() throws {
        let search = AlphaBetaSearch(game: oxo)
        let result = try #require(try search.run(oxo.state("XX. OO. ..."), limits: SearchLimits(), seed: 1))
        #expect(result.move == 2)
        #expect(result.score == Double(AlphaBetaSearch<NoughtsAndCrosses>.winScore - 1))
        #expect(result.line == [2])
        #expect(result.isProven)
    }

    @Test func findsAForcedWinAndItsLine() throws {
        // X makes a fork at 2 or 6 and wins two moves later.
        let state = oxo.state("X.. .O. ..X", toMove: .black)
        let result = try #require(try AlphaBetaSearch(game: oxo).run(state, limits: SearchLimits(), seed: 3))
        #expect([2, 6].contains(result.move))
        #expect(result.score == Double(AlphaBetaSearch<NoughtsAndCrosses>.winScore - 3))
        #expect(result.line.count == 3)
        var end = state
        for move in result.line { end = oxo.applying(move, to: end) }
        #expect(oxo.outcome(of: end) == .win(.black))
    }

    @Test func blocksALoss() throws {
        let result = try #require(try AlphaBetaSearch(game: oxo)
            .run(oxo.state("OO. .X. ...", toMove: .black), limits: SearchLimits(), seed: 1))
        #expect(result.move == 2)
    }

    @Test func provesTheOpeningIsDrawn() throws {
        let result = try #require(try AlphaBetaSearch(game: oxo)
            .run(oxo.initialState(), limits: SearchLimits(), seed: 1))
        #expect(result.score == 0)
        #expect(result.isProven)
        #expect(result.depth == 9)
    }

    @Test func perfectPlayFromBothSidesDraws() throws {
        let search = AlphaBetaSearch(game: oxo)
        var state = oxo.initialState()
        var seed: UInt64 = 10
        while oxo.outcome(of: state) == .ongoing {
            let result = try #require(try search.run(state, limits: SearchLimits(), seed: seed))
            state = oxo.applying(result.move, to: state)
            seed += 1
        }
        #expect(oxo.outcome(of: state) == .draw)
    }

    /// Checked against exhaustive minimax, with and without repeat turns.
    @Test(arguments: [false, true])
    func agreesWithMinimaxOnEveryNimPosition(bonus: Bool) throws {
        let nim = Nim(heaps: [2, 3, 4], bonusForEmptying: bonus)
        let search = AlphaBetaSearch(game: nim)
        var memo: [Nim.State: Int] = [:]
        for state in allStates(nim) where nim.outcome(of: state) == .ongoing {
            let truth = solve(nim, state, memo: &memo)
            let result = try #require(try search.run(state, limits: SearchLimits(), seed: 7))
            #expect(sign(result.score) == truth, "\(state)")
            #expect(result.isProven)
            let child = nim.applying(result.move, to: state)
            let kept = solve(nim, child, memo: &memo)
            #expect((child.side == state.side ? kept : -kept) == truth, "\(state) \(result.move)")
        }
    }

    @Test func agreesWithMinimaxOnNoughtsAndCrosses() throws {
        let search = AlphaBetaSearch(game: oxo)
        var memo: [NoughtsAndCrosses.State: Int] = [:]
        let states = allStates(oxo).filter { oxo.outcome(of: $0) == .ongoing }
        for state in stride(from: 0, to: states.count, by: 17).map({ states[$0] }) {
            let result = try #require(try search.run(state, limits: SearchLimits(), seed: 2))
            #expect(sign(result.score) == solve(oxo, state, memo: &memo), "\(state)")
        }
    }

    @Test func repeatTurnsKeepTheSameSideInTheLine() throws {
        let nim = Nim(heaps: [1, 1, 1], bonusForEmptying: true)
        let result = try #require(try AlphaBetaSearch(game: nim)
            .run(nim.initialState(), limits: SearchLimits(), seed: 1))
        // Black empties all three heaps in one run of turns.
        #expect(result.score == Double(AlphaBetaSearch<Nim>.winScore - 3))
        #expect(result.line.count == 3)
    }

    @Test func aGameThatIsOverHasNoMove() throws {
        let search = AlphaBetaSearch(game: oxo)
        #expect(try search.run(oxo.state("XXX OO. ..."), limits: SearchLimits(), seed: 1) == nil)
        #expect(try search.run(oxo.state("XOX XOO OXX"), limits: SearchLimits(), seed: 1) == nil)
    }

    @Test func repeatsWithASeedAndVariesAcrossSeeds() throws {
        let search = AlphaBetaSearch(game: oxo)
        func move(_ seed: UInt64) throws -> Int {
            try #require(try search.run(oxo.initialState(), limits: SearchLimits(), seed: seed)).move
        }
        var seen: Set<Int> = []
        for seed: UInt64 in 0..<12 {
            let first = try move(seed)
            #expect(try move(seed) == first)
            seen.insert(first)
        }
        #expect(seen.count > 1)
    }

    @Test func randomnessStaysWithinTheMargin() throws {
        let search = AlphaBetaSearch(game: oxo)
        // At depth 1 the centre is worth 4, a corner 3 and an edge 2.
        func moves(chance: Double, margin: Double) throws -> Set<Int> {
            Set(try (0..<60).map { seed in
                try #require(try search.run(oxo.initialState(), limits: SearchLimits(depth: 1),
                                            chance: chance, margin: margin, seed: UInt64(seed))).move
            })
        }
        #expect(try moves(chance: 0, margin: 5) == [4])
        #expect(try moves(chance: 1, margin: 1) == [0, 2, 4, 6, 8])
        #expect(try moves(chance: 1, margin: 2).count == 9)
    }

    @Test func randomnessNeverGivesTheGameAway() throws {
        let search = AlphaBetaSearch(game: oxo)
        for seed: UInt64 in 0..<20 {
            let block = try #require(try search.run(oxo.state("OO. .X. ..."), limits: SearchLimits(),
                                                    chance: 1, margin: 1_000, seed: seed))
            #expect(block.move == 2)
            let win = try #require(try search.run(oxo.state("XX. OO. ..."), limits: SearchLimits(),
                                                  chance: 1, margin: 1_000, seed: seed))
            #expect(win.move == 2)
        }
    }

    @Test func stopsAtTheDepthLimit() throws {
        let result = try #require(try AlphaBetaSearch(game: Endless())
            .run(0, limits: SearchLimits(depth: 3), seed: 1))
        #expect(result.depth == 3)
        #expect(!result.isProven)
        #expect(!result.line.isEmpty && result.line.count <= 3)
    }

    @Test func stopsAtTheNodeLimit() throws {
        let result = try #require(try AlphaBetaSearch(game: Endless())
            .run(0, limits: SearchLimits(nodes: 500), seed: 1))
        #expect(result.nodes == 501)
        #expect(result.depth >= 1)
    }

    @Test func aTinyNodeLimitStillFinishesOneIteration() throws {
        let result = try #require(try AlphaBetaSearch(game: Endless())
            .run(0, limits: SearchLimits(nodes: 1), seed: 1))
        #expect(result.depth == 1)
    }

    @Test func stopsAtTheTimeLimit() throws {
        let clock = ContinuousClock()
        let taken = try clock.measure {
            _ = try AlphaBetaSearch(game: Endless()).run(0, limits: SearchLimits(time: .milliseconds(100)), seed: 1)
        }
        #expect(taken >= .milliseconds(100))
        #expect(taken < .seconds(2))
    }

    @Test func evaluationsAreKeptBelowForcedScores() throws {
        let result = try #require(try AlphaBetaSearch(game: Endless(value: 5_000_000))
            .run(0, limits: SearchLimits(depth: 2), seed: 1))
        #expect(abs(result.score) < Double(AlphaBetaSearch<Endless>.forcedScore))
        #expect(!result.isProven)
    }

    @Test func usesTheOrderingHookWithoutChangingTheAnswer() throws {
        let plain = try #require(try AlphaBetaSearch(game: oxo)
            .run(oxo.state("X.. .O. ..X"), limits: SearchLimits(), seed: 4))
        let reversed = try #require(try AlphaBetaSearch(game: oxo, ordering: { $1.reversed() })
            .run(oxo.state("X.. .O. ..X"), limits: SearchLimits(), seed: 4))
        #expect(plain.move == reversed.move)
        #expect(plain.score == reversed.score)
    }

    @Test func aFullTableStillGivesTheRightAnswer() throws {
        let result = try #require(try AlphaBetaSearch(game: oxo, tableCapacity: 3)
            .run(oxo.initialState(), limits: SearchLimits(), seed: 1))
        #expect(result.score == 0)
        #expect(result.isProven)
    }

    @Test func cancelsCleanly() async throws {
        let search = AlphaBetaSearch(game: Endless())
        let task = Task { try await search.search(0, limits: SearchLimits(), seed: 1) }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @MainActor
    @Test func theMainActorStaysFreeWhileSearching() async throws {
        let search = AlphaBetaSearch(game: Endless())
        let task = Task { try await search.search(0, limits: SearchLimits(), seed: 1) }
        // This would never return if the search ran on the main actor.
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
