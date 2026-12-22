import Foundation

public struct SearchResult<Move: Hashable & Sendable>: Hashable, Sendable {
    /// The move to play.
    public let move: Move
    /// For the side to move. Alpha-beta gives evaluation points; Monte Carlo a win rate, 0 to 1.
    public let score: Double
    /// The line the search expects, starting with `move`.
    public let line: [Move]
    /// Alpha-beta: the deepest iteration finished. Monte Carlo: the length of `line`.
    public let depth: Int
    /// Positions searched, or playouts run.
    public let nodes: Int
    /// The score is certain: every line was followed to the end of the game, or a win is forced.
    public let isProven: Bool
}
