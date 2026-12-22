import Foundation

/// The computer opponent: the right search for a game, at a level.
public struct ComputerPlayer<G: Game>: Sendable {
    public let game: G
    public let level: Level
    public let ordering: AlphaBetaSearch<G>.MoveOrdering?
    public let policy: MonteCarloSearch<G>.PlayoutPolicy?

    public init(
        game: G,
        level: Level,
        ordering: AlphaBetaSearch<G>.MoveOrdering? = nil,
        policy: MonteCarloSearch<G>.PlayoutPolicy? = nil
    ) {
        self.game = game
        self.level = level
        self.ordering = ordering
        self.policy = policy
    }

    /// Thinks away from the caller's actor. Returns `nil` if the game is over, and
    /// throws `CancellationError` if the task is cancelled.
    @concurrent
    public func think(about state: G.State, seed: UInt64) async throws -> SearchResult<G.Move>? {
        let settings = game.settings(for: level)
        switch game.searchMethod {
        case .alphaBeta:
            return try AlphaBetaSearch(game: game, ordering: ordering)
                .run(state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        case .monteCarlo:
            return try MonteCarloSearch(game: game, policy: policy)
                .run(state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        }
    }
}
