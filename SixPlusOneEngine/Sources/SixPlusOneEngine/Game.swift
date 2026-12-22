import Foundation

/// The two sides. Whoever moves first plays black.
public enum Side: String, Hashable, Codable, Sendable, CaseIterable {
    case black, white

    public var opponent: Side { self == .black ? .white : .black }
}

public enum Outcome: Hashable, Codable, Sendable {
    case ongoing
    case win(Side)
    case draw
}

/// Which search a game is played with.
public enum SearchMethod: Hashable, Sendable {
    case alphaBeta
    case monteCarlo
}

/// The rules of one edition.
///
/// A `Move` is everything one player does in one turn: a whole multi-jump, or a mill
/// together with its removal. After a move the same side may be to move again, so
/// nothing may assume that sides alternate.
///
/// Anything that affects the result, such as a draw-rule move counter, belongs in `State`.
public protocol Game: Sendable {
    associatedtype State: Hashable & Codable & Sendable
    associatedtype Move: Hashable & Codable & Sendable

    func initialState() -> State
    func sideToMove(in state: State) -> Side
    /// Legal moves, always in the same order for the same state. Empty once the game is over.
    func legalMoves(in state: State) -> [Move]
    /// The state after `move`, which must be legal in `state`.
    func applying(_ move: Move, to state: State) -> State
    func outcome(of state: State) -> Outcome

    /// How good an unfinished position looks for `side`. Higher is better, zero is level.
    /// It must be the negation of the value for the other side.
    func evaluate(_ state: State, for side: Side) -> Int

    var searchMethod: SearchMethod { get }
    /// How strongly the computer plays at each level. Editions tune these.
    func settings(for level: Level) -> LevelSettings
}

extension Game {
    public var searchMethod: SearchMethod { .alphaBeta }

    public func settings(for level: Level) -> LevelSettings {
        .standard(level, method: searchMethod)
    }
}
