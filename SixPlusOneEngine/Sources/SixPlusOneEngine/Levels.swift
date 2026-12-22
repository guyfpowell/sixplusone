import Foundation

public enum Level: String, Hashable, Codable, Sendable, CaseIterable {
    case easy, medium, hard
}

/// Where a search stops. `nil` means no limit of that kind.
public struct SearchLimits: Hashable, Sendable {
    /// Alpha-beta only: the deepest iteration, in moves.
    public var depth: Int?
    /// Positions searched by alpha-beta, or playouts for Monte Carlo.
    public var nodes: Int?
    public var time: Duration?

    public init(depth: Int? = nil, nodes: Int? = nil, time: Duration? = nil) {
        self.depth = depth
        self.nodes = nodes
        self.time = time
    }
}

public struct LevelSettings: Hashable, Sendable {
    public var limits: SearchLimits
    /// How often the computer is allowed to play something other than its best move, 0 to 1.
    public var chance: Double
    /// How much worse than the best that other move may be. Alpha-beta counts this in
    /// evaluation points; Monte Carlo in win rate, 0 to 1.
    public var margin: Double

    public init(limits: SearchLimits, chance: Double = 0, margin: Double = 0) {
        self.limits = limits
        self.chance = chance
        self.margin = margin
    }

    /// Starting values, to be tuned for each edition.
    public static func standard(_ level: Level, method: SearchMethod) -> LevelSettings {
        switch (method, level) {
        case (.alphaBeta, .easy):
            LevelSettings(limits: SearchLimits(depth: 2, time: .milliseconds(500)), chance: 0.4, margin: 30)
        case (.alphaBeta, .medium):
            LevelSettings(limits: SearchLimits(depth: 6, time: .milliseconds(1500)), chance: 0.1, margin: 10)
        case (.alphaBeta, .hard):
            LevelSettings(limits: SearchLimits(time: .seconds(3)))
        case (.monteCarlo, .easy):
            LevelSettings(limits: SearchLimits(nodes: 1_000, time: .milliseconds(500)), chance: 0.4, margin: 0.15)
        case (.monteCarlo, .medium):
            LevelSettings(limits: SearchLimits(nodes: 10_000, time: .milliseconds(1500)), chance: 0.1, margin: 0.05)
        case (.monteCarlo, .hard):
            LevelSettings(limits: SearchLimits(time: .seconds(3)))
        }
    }
}
