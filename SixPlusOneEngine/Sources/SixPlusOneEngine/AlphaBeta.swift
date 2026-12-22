import Foundation

/// Negamax with alpha-beta pruning, iterative deepening and a transposition table.
///
/// Results repeat for the same seed when the limits are depth or nodes. A time limit
/// depends on the speed of the device.
public struct AlphaBetaSearch<G: Game>: Sendable {
    /// Returns the legal moves in the order they should be tried. It must not add or drop any.
    public typealias MoveOrdering = @Sendable (G.State, [G.Move]) -> [G.Move]

    /// The score of an immediate win. A win `n` moves away scores `winScore - n`.
    public static var winScore: Int { 1_000_000 }
    /// Scores beyond this, either way, are forced results. Evaluations are kept inside it.
    public static var forcedScore: Int { 900_000 }

    public let game: G
    public let ordering: MoveOrdering?
    public let tableCapacity: Int

    public init(game: G, ordering: MoveOrdering? = nil, tableCapacity: Int = 500_000) {
        self.game = game
        self.ordering = ordering
        self.tableCapacity = tableCapacity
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
    /// The first iteration always finishes, so there is a sensible move however tight the limits.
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

        var context = Context(limits: limits, capacity: tableCapacity)
        var generator = SeededGenerator(seed: seed)
        let margin = max(0, Int(margin.rounded()))
        let side = game.sideToMove(in: state)

        var order = ordered(moves, in: state, first: nil)
        var completed: Iteration?

        for depth in 1...max(1, limits.depth ?? 64) {
            context.canStop = completed != nil
            do {
                let iteration = try searchRoot(state, side: side, moves: order, depth: depth,
                                               margin: margin, context: &context)
                completed = iteration
                order = [iteration.bestMove] + order.filter { $0 != iteration.bestMove }
                if iteration.isProven { break }
            } catch is LimitReached {
                break
            }
        }

        // The first iteration cannot be stopped by a limit, only by cancellation, which throws.
        let iteration = completed!

        // Choose among the near-best, in the game's own move order so that a seed repeats.
        let allowed = generator.unit() < chance ? margin : 0
        let best = iteration.bestScore
        let candidates = moves.filter { move in
            guard let score = iteration.scores[move] else { return false }
            if abs(best) > Self.forcedScore { return score == best }
            // Never give a game away for the sake of variety.
            return score >= best - allowed && score > -Self.forcedScore
        }
        let chosen = candidates[generator.index(below: candidates.count)]

        return SearchResult(
            move: chosen,
            score: Double(iteration.scores[chosen]!),
            line: mainLine(from: state, first: chosen, length: iteration.depth, table: context.table),
            depth: iteration.depth,
            nodes: context.nodes,
            isProven: iteration.isProven
        )
    }

    // MARK: - Internals

    private struct LimitReached: Error {}

    private enum Bound { case exact, lower, upper }

    private struct Entry {
        var depth: Int
        var score: Int
        var bound: Bound
        var move: G.Move
        var isComplete: Bool
    }

    private struct Iteration {
        var depth: Int
        var bestMove: G.Move
        var bestScore: Int
        /// Exact scores, only for moves within the margin of the best.
        var scores: [G.Move: Int]
        var isProven: Bool
    }

    private struct Context {
        let maxNodes: Int?
        let deadline: ContinuousClock.Instant?
        let capacity: Int
        var table: [G.State: Entry] = [:]
        var nodes = 0
        var canStop = false

        init(limits: SearchLimits, capacity: Int) {
            maxNodes = limits.nodes
            deadline = limits.time.map { ContinuousClock.now + $0 }
            self.capacity = capacity
        }

        mutating func visit() throws {
            nodes += 1
            if canStop, let maxNodes, nodes > maxNodes { throw LimitReached() }
            if nodes & 255 == 0 {
                try Task.checkCancellation()
                if canStop, let deadline, ContinuousClock.now >= deadline { throw LimitReached() }
            }
        }
    }

    private func searchRoot(
        _ state: G.State, side: Side, moves: [G.Move], depth: Int, margin: Int, context: inout Context
    ) throws -> Iteration {
        let infinity = Self.winScore + 1
        var best = -infinity
        var bestMove = moves[0]
        var scores: [G.Move: Int] = [:]
        var allComplete = true

        for move in moves {
            // A window just under the margin: anything inside it gets an exact score.
            let alpha = best == -infinity ? -infinity : best - margin - 1
            let child = try searchChild(of: state, move: move, side: side, depth: depth,
                                        alpha: alpha, beta: infinity, ply: 0, context: &context)
            allComplete = allComplete && child.isComplete
            if child.score > alpha { scores[move] = child.score }
            if child.score > best {
                best = child.score
                bestMove = move
            }
        }
        return Iteration(depth: depth, bestMove: bestMove, bestScore: best, scores: scores,
                         isProven: allComplete || abs(best) > Self.forcedScore)
    }

    /// The value of `move` for `side`, which made it.
    private func searchChild(
        of state: G.State, move: G.Move, side: Side, depth: Int,
        alpha: Int, beta: Int, ply: Int, context: inout Context
    ) throws -> (score: Int, isComplete: Bool) {
        let child = game.applying(move, to: state)
        // The same side may move again, in which case the point of view does not change.
        if game.sideToMove(in: child) == side {
            return try negamax(child, depth: depth - 1, alpha: alpha, beta: beta,
                               ply: ply + 1, context: &context)
        }
        let result = try negamax(child, depth: depth - 1, alpha: -beta, beta: -alpha,
                                 ply: ply + 1, context: &context)
        return (-result.score, result.isComplete)
    }

    private func negamax(
        _ state: G.State, depth: Int, alpha: Int, beta: Int, ply: Int, context: inout Context
    ) throws -> (score: Int, isComplete: Bool) {
        try context.visit()
        let side = game.sideToMove(in: state)

        switch game.outcome(of: state) {
        case .win(let winner):
            return (winner == side ? Self.winScore - ply : ply - Self.winScore, true)
        case .draw:
            return (0, true)
        case .ongoing:
            break
        }
        if depth <= 0 {
            let limit = Self.forcedScore - 1
            return (min(limit, max(-limit, game.evaluate(state, for: side))), false)
        }

        var alpha = alpha
        var beta = beta
        let entry = context.table[state]
        if let entry, entry.isComplete || entry.depth >= depth {
            let score = fromTable(entry.score, ply: ply)
            switch entry.bound {
            case .exact: return (score, entry.isComplete)
            case .lower: alpha = max(alpha, score)
            case .upper: beta = min(beta, score)
            }
            if alpha >= beta { return (score, entry.isComplete) }
        }

        let moves = ordered(game.legalMoves(in: state), in: state, first: entry?.move)
        guard !moves.isEmpty else { return (0, true) }

        let originalAlpha = alpha
        var best = -Self.winScore - 1
        var bestMove = moves[0]
        var isComplete = true

        for move in moves {
            let child = try searchChild(of: state, move: move, side: side, depth: depth,
                                        alpha: alpha, beta: beta, ply: ply, context: &context)
            if child.score > best {
                best = child.score
                bestMove = move
            }
            alpha = max(alpha, best)
            if alpha >= beta {
                // A cut-off rests only on the move that caused it.
                isComplete = child.isComplete
                break
            }
            isComplete = isComplete && child.isComplete
        }

        if context.table.count < context.capacity || entry != nil {
            let bound: Bound = best <= originalAlpha ? .upper : best >= beta ? .lower : .exact
            context.table[state] = Entry(depth: depth, score: toTable(best, ply: ply), bound: bound,
                                         move: bestMove, isComplete: isComplete)
        }
        return (best, isComplete)
    }

    /// Forced scores are stored as a distance from the position, not from the root.
    private func toTable(_ score: Int, ply: Int) -> Int {
        score > Self.forcedScore ? score + ply : score < -Self.forcedScore ? score - ply : score
    }

    private func fromTable(_ score: Int, ply: Int) -> Int {
        score > Self.forcedScore ? score - ply : score < -Self.forcedScore ? score + ply : score
    }

    private func ordered(_ moves: [G.Move], in state: G.State, first: G.Move?) -> [G.Move] {
        var result = ordering?(state, moves) ?? moves
        if let first, let index = result.firstIndex(of: first) {
            result.remove(at: index)
            result.insert(first, at: 0)
        }
        return result
    }

    private func mainLine(
        from state: G.State, first: G.Move, length: Int, table: [G.State: Entry]
    ) -> [G.Move] {
        var line = [first]
        var state = game.applying(first, to: state)
        while line.count < length, game.outcome(of: state) == .ongoing,
              let move = table[state]?.move {
            line.append(move)
            state = game.applying(move, to: state)
        }
        return line
    }
}
