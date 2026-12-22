import Foundation

/// Monte Carlo tree search using UCT.
///
/// Results repeat for the same seed when the limit is a number of playouts.
public struct MonteCarloSearch<G: Game>: Sendable {
    /// Picks the next move of a playout from the legal moves, which are never empty.
    public typealias PlayoutPolicy = @Sendable (G.State, [G.Move], inout SeededGenerator) -> G.Move

    public let game: G
    public let policy: PlayoutPolicy?
    public let exploration: Double
    /// A playout this long is scored as a draw, so a game that can cycle still ends.
    public let playoutLimit: Int

    private static var defaultPlayouts: Int { 10_000 }

    public init(game: G, policy: PlayoutPolicy? = nil, exploration: Double = 1.41, playoutLimit: Int = 1_000) {
        self.game = game
        self.policy = policy
        self.exploration = exploration
        self.playoutLimit = playoutLimit
    }

    /// Searches away from the caller's actor. Cancelling the task stops the search.
    @concurrent
    public func search(
        _ state: G.State,
        limits: SearchLimits,
        chance: Double = 0,
        margin: Double = 0,
        seed: UInt64
    ) async throws -> SearchResult<G.Move>? {
        try run(state, limits: limits, chance: chance, margin: margin, seed: seed)
    }

    /// The same search on the current thread. Returns `nil` if the game is over.
    ///
    /// Every legal move is tried at least once, however tight the limits.
    public func run(
        _ state: G.State,
        limits: SearchLimits,
        chance: Double = 0,
        margin: Double = 0,
        seed: UInt64
    ) throws -> SearchResult<G.Move>? {
        try Task.checkCancellation()
        let moves = game.legalMoves(in: state)
        guard game.outcome(of: state) == .ongoing, !moves.isEmpty else { return nil }

        // A winning move needs no search.
        let side = game.sideToMove(in: state)
        if let win = moves.first(where: { game.outcome(of: game.applying($0, to: state)) == .win(side) }) {
            return SearchResult(move: win, score: 1, line: [win], depth: 1, nodes: 0, isProven: true)
        }

        var generator = SeededGenerator(seed: seed)
        let root = makeNode(state, move: nil, mover: side)
        let deadline = limits.time.map { ContinuousClock.now + $0 }
        // With no limit at all, stop somewhere.
        let playouts = limits.nodes ?? (limits.time == nil ? Self.defaultPlayouts : Int.max)
        var count = 0

        while count < playouts || !root.untried.isEmpty {
            if count & 63 == 0 {
                try Task.checkCancellation()
                if let deadline, root.untried.isEmpty, ContinuousClock.now >= deadline { break }
            }
            iterate(from: root, generator: &generator)
            count += 1
        }

        let mostVisited = root.children.max { $0.visits < $1.visits }!
        var chosen = mostVisited
        if generator.unit() < chance {
            let floor = mostVisited.rate - margin
            let candidates = root.children.filter { $0.rate >= floor }
            chosen = candidates[generator.index(below: candidates.count)]
        }

        var line: [G.Move] = []
        var node: Node? = chosen
        while let current = node {
            line.append(current.move!)
            node = current.children.max { $0.visits < $1.visits }
        }

        return SearchResult(move: chosen.move!, score: chosen.rate, line: line,
                            depth: line.count, nodes: count, isProven: false)
    }

    // MARK: - Internals

    private final class Node {
        let state: G.State
        let move: G.Move?
        /// The side that moved into this position. `total` counts results for that side.
        let mover: Side
        var untried: [G.Move]
        var children: [Node] = []
        var visits = 0
        var total = 0.0

        var rate: Double { visits == 0 ? 0 : total / Double(visits) }

        init(state: G.State, move: G.Move?, mover: Side, untried: [G.Move]) {
            self.state = state
            self.move = move
            self.mover = mover
            self.untried = untried
        }
    }

    private func makeNode(_ state: G.State, move: G.Move?, mover: Side) -> Node {
        let untried = game.outcome(of: state) == .ongoing ? game.legalMoves(in: state) : []
        return Node(state: state, move: move, mover: mover, untried: untried)
    }

    private func iterate(from root: Node, generator: inout SeededGenerator) {
        var path = [root]
        var node = root

        while node.untried.isEmpty, !node.children.isEmpty {
            let logVisits = log(Double(node.visits))
            var best = node.children[0]
            var bestValue = -Double.infinity
            for child in node.children {
                let value = child.rate + exploration * (logVisits / Double(child.visits)).squareRoot()
                if value > bestValue {
                    bestValue = value
                    best = child
                }
            }
            node = best
            path.append(node)
        }

        if !node.untried.isEmpty {
            let move = node.untried.remove(at: generator.index(below: node.untried.count))
            let child = makeNode(game.applying(move, to: node.state), move: move,
                                 mover: game.sideToMove(in: node.state))
            node.children.append(child)
            node = child
            path.append(node)
        }

        let outcome = playout(from: node.state, generator: &generator)
        for visited in path {
            visited.visits += 1
            switch outcome {
            case .win(let winner): visited.total += winner == visited.mover ? 1 : 0
            case .draw, .ongoing: visited.total += 0.5
            }
        }
    }

    private func playout(from state: G.State, generator: inout SeededGenerator) -> Outcome {
        var state = state
        for _ in 0..<playoutLimit {
            let outcome = game.outcome(of: state)
            if outcome != .ongoing { return outcome }
            let moves = game.legalMoves(in: state)
            if moves.isEmpty { return .draw }
            let move = policy?(state, moves, &generator) ?? moves[generator.index(below: moves.count)]
            state = game.applying(move, to: state)
        }
        return game.outcome(of: state)
    }
}
