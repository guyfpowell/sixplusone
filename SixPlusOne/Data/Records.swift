import Foundation
import SixPlusOneEngine

/// A person, however many devices they were added on.
struct PlayerRef: Hashable, Identifiable {
    let id: UUID
    let name: String
}

/// Where a player sits. In solo, You are near and the computer is far.
enum Seat: Hashable {
    case near, far

    var other: Seat { self == .near ? .far : .near }
}

/// Who is playing, and where they sit.
enum Opponents: Hashable {
    case pair(near: PlayerRef, far: PlayerRef)
    case solo(Level)

    var isSolo: Bool {
        if case .solo = self { true } else { false }
    }

    func name(_ seat: Seat) -> String {
        switch self {
        case .pair(let near, let far): seat == .near ? near.name : far.name
        case .solo: seat == .near ? "You" : "Computer"
        }
    }

    /// The same whichever seat each player is in.
    var key: ContestKey {
        switch self {
        case .pair(let near, let far): .rivalry(near.id, far.id)
        case .solo(let level): .solo(level)
        }
    }
}

/// What a record, a saved game or the turn to start belongs to.
enum ContestKey: Hashable {
    case pair(UUID, UUID)
    case solo(Level)

    static func rivalry(_ a: UUID, _ b: UUID) -> ContestKey {
        a.uuidString < b.uuidString ? .pair(a, b) : .pair(b, a)
    }
}

/// A finished game, with its players resolved.
struct LoggedGame: Hashable {
    enum Contest: Hashable {
        case pair(black: PlayerRef, white: PlayerRef)
        case solo(Level, youPlayedBlack: Bool)
    }

    let id: UUID
    let edition: Int
    let contest: Contest
    /// Nil for a draw.
    let winner: Side?
    let resigned: Bool
    let date: Date

    var key: ContestKey {
        switch contest {
        case .pair(let black, let white): .rivalry(black.id, white.id)
        case .solo(let level, _): .solo(level)
        }
    }
}

/// The record between two players.
struct Rivalry: Hashable {
    struct Streak: Hashable {
        let winner: PlayerRef
        let count: Int
    }

    let first: PlayerRef
    let second: PlayerRef
    var firstWins = 0
    var secondWins = 0
    var draws = 0
    var streak: Streak?
    var lastPlayed: Date?

    /// For example "14–11, 3 drawn".
    var summary: String {
        Records.summary(firstWins, secondWins, draws: draws)
    }
}

/// Your record against one level of the computer.
struct SoloRecord: Hashable {
    var wins = 0
    var losses = 0
    var draws = 0
    var lastPlayed: Date?

    var summary: String {
        Records.summary(wins, losses, draws: draws)
    }
}

/// Records are always worked out from the log.
enum Records {
    static func summary(_ a: Int, _ b: Int, draws: Int) -> String {
        draws == 0 ? "\(a)–\(b)" : "\(a)–\(b), \(draws) drawn"
    }

    /// `games` must be oldest first.
    static func rivalry(_ first: PlayerRef, _ second: PlayerRef, in games: [LoggedGame]) -> Rivalry {
        var record = Rivalry(first: first, second: second)
        let key = ContestKey.rivalry(first.id, second.id)
        for game in games where game.key == key {
            guard case .pair(let black, let white) = game.contest else { continue }
            record.lastPlayed = game.date
            guard let side = game.winner else {
                record.draws += 1
                record.streak = nil
                continue
            }
            let winner = side == .black ? black : white
            if winner.id == first.id { record.firstWins += 1 } else { record.secondWins += 1 }
            let run = record.streak?.winner.id == winner.id ? record.streak!.count : 0
            record.streak = Rivalry.Streak(winner: winner, count: run + 1)
        }
        return record
    }

    /// Every pair that has played, most recent first. `games` must be oldest first.
    static func rivalries(in games: [LoggedGame]) -> [Rivalry] {
        var seen: Set<ContestKey> = []
        var result: [Rivalry] = []
        for game in games.reversed() {
            guard case .pair(let black, let white) = game.contest, seen.insert(game.key).inserted else { continue }
            let (first, second) = black.name.localizedCaseInsensitiveCompare(white.name) == .orderedDescending
                ? (white, black) : (black, white)
            result.append(rivalry(first, second, in: games))
        }
        return result
    }

    static func solo(_ level: Level, in games: [LoggedGame]) -> SoloRecord {
        var record = SoloRecord()
        for game in games {
            guard case .solo(level, let youPlayedBlack) = game.contest else { continue }
            record.lastPlayed = game.date
            if let winner = game.winner {
                if (winner == .black) == youPlayedBlack { record.wins += 1 } else { record.losses += 1 }
            } else {
                record.draws += 1
            }
        }
        return record
    }
}
