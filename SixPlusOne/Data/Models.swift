import Foundation
import SwiftData

// CloudKit's rules apply to every model: no unique constraints, every property
// optional or with a default, every relationship optional. There are no
// relationships: records point at players by id, so that each syncs on its own.

@Model
nonisolated final class Player {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date.distantPast

    init(id: UUID = UUID(), name: String, createdAt: Date) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
    }
}

/// One finished game. Only ever added, never changed.
@Model
nonisolated final class GameLogEntry {
    var id: UUID = UUID()
    var edition: Int = 0
    /// Both nil for a solo game.
    var blackPlayerID: UUID?
    var whitePlayerID: UUID?
    /// Set for a solo game only.
    var soloLevel: String?
    var youPlayedBlack: Bool = true
    /// "black", "white" or "draw".
    var winner: String = "draw"
    var resigned: Bool = false
    var date: Date = Date.distantPast

    init(id: UUID = UUID(), edition: Int, date: Date) {
        self.id = id
        self.edition = edition
        self.date = date
    }
}

@Model
nonisolated final class SavedGame {
    var id: UUID = UUID()
    var edition: Int = 0
    /// Who sits where. Both nil for a solo game, where the near seat is You.
    var nearPlayerID: UUID?
    var farPlayerID: UUID?
    var soloLevel: String?
    var nearPlaysBlack: Bool = true
    var isTable: Bool = true
    var state: Data = Data()
    var savedAt: Date = Date.distantPast

    init(edition: Int, savedAt: Date) {
        self.edition = edition
        self.savedAt = savedAt
    }
}

/// A free game used up, or the edition kept as the One. Only ever added, so that
/// two devices can never disagree: the earliest One stands, and a used game stays used.
@Model
nonisolated final class Ownership {
    static let used = "used"
    static let one = "one"

    var id: UUID = UUID()
    /// `used` or `one`.
    var kind: String = Ownership.used
    var edition: Int = 0
    var date: Date = Date.distantPast

    init(id: UUID = UUID(), kind: String, edition: Int, date: Date) {
        self.id = id
        self.kind = kind
        self.edition = edition
        self.date = date
    }
}
