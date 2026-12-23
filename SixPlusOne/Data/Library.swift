import Foundation
import OSLog
import SixPlusOneEngine
import SwiftData

enum PlayerNameError: Error, Equatable, LocalizedError {
    case empty, tooLong, taken, same

    var errorDescription: String? {
        switch self {
        case .empty: "Enter a name"
        case .tooLong: "\(Library.nameLimit) letters at most"
        case .taken: "Already a player"
        case .same: "Two different names"
        }
    }
}

/// A game put by, to be carried on later.
struct SavedSnapshot: Equatable {
    var edition: Int
    var opponents: Opponents
    var blackSeat: Seat
    var isTable: Bool
    var state: Data
    var savedAt: Date
}

/// Everything read from and written to the store.
///
/// Two devices can each add the same person before they sync. Rather than rewrite
/// the log, players whose names match are treated as one when read: the earliest
/// added stands for them all. Games are counted by their own id, so none counts twice.
struct Library {
    static let nameLimit = 12

    let context: ModelContext
    var now: () -> Date = Date.init
    /// Where the last pair to play is kept: deleting a player deletes their games,
    /// so the log alone cannot say who sat down last.
    var defaults: UserDefaults = .standard

    private static let log = Logger(subsystem: "com.sixplusone.SixPlusOne", category: "library")

    // MARK: - Players

    /// One entry for each person, in the order they were added.
    func players() -> [PlayerRef] {
        let rows = sortedPlayers()
        var seen: Set<String> = []
        return rows.compactMap { row in
            seen.insert(Self.nameKey(row.name)).inserted ? PlayerRef(id: row.id, name: row.name) : nil
        }
    }

    @discardableResult
    func addPlayer(_ name: String) throws -> PlayerRef {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { throw PlayerNameError.empty }
        if name.count > Self.nameLimit { throw PlayerNameError.tooLong }
        let key = Self.nameKey(name)
        if sortedPlayers().contains(where: { Self.nameKey($0.name) == key }) { throw PlayerNameError.taken }
        let player = Player(name: name, createdAt: now())
        context.insert(player)
        save()
        return PlayerRef(id: player.id, name: name)
    }

    /// Removes the player, their games and their saved games.
    func deletePlayer(_ player: PlayerRef) {
        let rows = sortedPlayers()
        let key = Self.nameKey(player.name)
        let matching = rows.filter { $0.id == player.id || Self.nameKey($0.name) == key }
        let ids = Set(matching.map(\.id) + [player.id])
        func involves(_ a: UUID?, _ b: UUID?) -> Bool {
            [a, b].contains { $0.map(ids.contains) ?? false }
        }
        for entry in fetch(GameLogEntry.self) where involves(entry.blackPlayerID, entry.whitePlayerID) {
            context.delete(entry)
        }
        for saved in fetch(SavedGame.self) where involves(saved.nearPlayerID, saved.farPlayerID) {
            context.delete(saved)
        }
        matching.forEach(context.delete)
        save()
    }

    static func nameKey(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: .caseInsensitive, locale: nil)
    }

    private func sortedPlayers() -> [Player] {
        fetch(Player.self).sorted {
            ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString)
        }
    }

    /// Every stored player id, mapped to the person it stands for.
    private func people() -> [UUID: PlayerRef] {
        var byName: [String: PlayerRef] = [:]
        var byID: [UUID: PlayerRef] = [:]
        for row in sortedPlayers() {
            let key = Self.nameKey(row.name)
            let person = byName[key] ?? PlayerRef(id: row.id, name: row.name)
            byName[key] = person
            byID[row.id] = person
        }
        return byID
    }

    /// The same players as they are known now: a duplicate synced mid-game can
    /// change which id stands for a person.
    private func current(_ opponents: Opponents) -> Opponents {
        guard case .pair(let near, let far) = opponents else { return opponents }
        let people = people()
        return .pair(near: people[near.id] ?? near, far: people[far.id] ?? far)
    }

    private static let lastPairKey = "lastPair"
    private static let lastPairDateKey = "lastPairDate"

    /// Who to put in the two seats when a game is about to start.
    ///
    /// The last pair to play, or the first two players added if no one has played. A seat
    /// whose player has since been deleted goes to another player, or is empty if there
    /// is no one else. Read fresh each time, so it follows the Players screen.
    func startingSeats() -> (first: PlayerRef?, second: PlayerRef?) {
        let everyone = players()
        guard !everyone.isEmpty else { return (nil, nil) }
        let people = people()
        var wanted: (UUID, UUID)?
        let lastLogged = history().last { game in
            if case .pair = game.contest { return true } else { return false }
        }
        if let stored = defaults.stringArray(forKey: Self.lastPairKey), stored.count == 2,
           let near = UUID(uuidString: stored[0]), let far = UUID(uuidString: stored[1]) {
            let when = Date(timeIntervalSince1970: defaults.double(forKey: Self.lastPairDateKey))
            if lastLogged.map({ when >= $0.date }) ?? true { wanted = (near, far) }
        }
        if wanted == nil, let lastLogged, case .pair(let black, let white) = lastLogged.contest {
            wanted = (black.id, white.id)
        }
        guard let wanted else {
            return (everyone[0], everyone.count > 1 ? everyone[1] : nil)
        }
        var first = people[wanted.0]
        var second = people[wanted.1]
        if first == second { second = nil }
        if first == nil { first = everyone.first { $0 != second } }
        if second == nil { second = everyone.first { $0 != first } }
        return (first, second)
    }

    // MARK: - Log

    func record(edition: Int, opponents: Opponents, blackSeat: Seat, winner: Seat?, resigned: Bool) {
        let entry = GameLogEntry(edition: edition, date: now())
        switch opponents {
        case .pair(let near, let far):
            entry.blackPlayerID = blackSeat == .near ? near.id : far.id
            entry.whitePlayerID = blackSeat == .near ? far.id : near.id
            defaults.set([near.id.uuidString, far.id.uuidString], forKey: Self.lastPairKey)
            defaults.set(entry.date.timeIntervalSince1970, forKey: Self.lastPairDateKey)
        case .solo(let level):
            entry.soloLevel = level.rawValue
            entry.youPlayedBlack = blackSeat == .near
        }
        entry.winner = winner.map { ($0 == blackSeat ? Side.black : .white).rawValue } ?? "draw"
        entry.resigned = resigned
        context.insert(entry)
        save()
    }

    /// Every finished game, oldest first.
    func history() -> [LoggedGame] {
        let people = people()
        var seen: Set<UUID> = []
        return fetch(GameLogEntry.self)
            .sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }
            .compactMap { entry in
                let contest: LoggedGame.Contest
                if let level = entry.soloLevel.flatMap(Level.init) {
                    contest = .solo(level, youPlayedBlack: entry.youPlayedBlack)
                } else if let black = entry.blackPlayerID.flatMap({ people[$0] }),
                          let white = entry.whitePlayerID.flatMap({ people[$0] }),
                          black != white {
                    contest = .pair(black: black, white: white)
                } else {
                    // A player not synced yet, or since deleted.
                    return nil
                }
                guard seen.insert(entry.id).inserted else { return nil }
                return LoggedGame(id: entry.id, edition: entry.edition, contest: contest,
                                  winner: Side(rawValue: entry.winner), resigned: entry.resigned,
                                  date: entry.date)
            }
    }

    func rivalries() -> [Rivalry] {
        Records.rivalries(in: history())
    }

    func rivalry(_ first: PlayerRef, _ second: PlayerRef) -> Rivalry {
        let people = people()
        return Records.rivalry(people[first.id] ?? first, people[second.id] ?? second, in: history())
    }

    func soloRecord(_ level: Level) -> SoloRecord {
        Records.solo(level, in: history())
    }

    /// Which seat plays black, and so moves first, in the next game.
    func blackSeat(
        edition: Int, opponents: Opponents, firstMove: FirstMove,
        coin: () -> Bool = { Bool.random() }
    ) -> Seat {
        if firstMove == .random { return coin() ? .near : .far }
        let opponents = current(opponents)
        let last = history().last { $0.edition == edition && $0.key == opponents.key }
        guard let last else { return .near }
        // Take turns: whoever did not start last time.
        switch (last.contest, opponents) {
        case (.pair(let black, _), .pair(let near, _)):
            return black.id == near.id ? .far : .near
        case (.solo(_, let youPlayedBlack), _):
            return youPlayedBlack ? .far : .near
        case (.pair, .solo):
            return .near
        }
    }

    // MARK: - Saved games

    func savedGame(edition: Int, opponents: Opponents) -> SavedSnapshot? {
        let people = people()
        return savedRows(edition: edition, key: current(opponents).key, people: people)
            .max { ($0.savedAt, $0.id.uuidString) < ($1.savedAt, $1.id.uuidString) }
            .flatMap { row in
                let stored: Opponents
                if let level = row.soloLevel.flatMap(Level.init) {
                    stored = .solo(level)
                } else if let near = row.nearPlayerID.flatMap({ people[$0] }),
                          let far = row.farPlayerID.flatMap({ people[$0] }) {
                    stored = .pair(near: near, far: far)
                } else {
                    return nil
                }
                return SavedSnapshot(edition: edition, opponents: stored,
                                     blackSeat: row.nearPlaysBlack ? .near : .far,
                                     isTable: row.isTable, state: row.state, savedAt: row.savedAt)
            }
    }

    /// Replaces any game already saved for this edition and these players.
    func saveGame(edition: Int, opponents: Opponents, blackSeat: Seat, isTable: Bool, state: Data) {
        removeSaved(edition: edition, key: current(opponents).key)
        let row = SavedGame(edition: edition, savedAt: now())
        switch opponents {
        case .pair(let near, let far):
            row.nearPlayerID = near.id
            row.farPlayerID = far.id
        case .solo(let level):
            row.soloLevel = level.rawValue
        }
        row.nearPlaysBlack = blackSeat == .near
        row.isTable = isTable
        row.state = state
        context.insert(row)
        save()
    }

    func discardSavedGame(edition: Int, opponents: Opponents) {
        removeSaved(edition: edition, key: current(opponents).key)
        save()
    }

    private func removeSaved(edition: Int, key: ContestKey) {
        savedRows(edition: edition, key: key, people: people()).forEach(context.delete)
    }

    private func savedRows(edition: Int, key: ContestKey, people: [UUID: PlayerRef]) -> [SavedGame] {
        fetch(SavedGame.self).filter { row in
            guard row.edition == edition else { return false }
            if let level = row.soloLevel.flatMap(Level.init) { return key == .solo(level) }
            guard let near = row.nearPlayerID.flatMap({ people[$0] }),
                  let far = row.farPlayerID.flatMap({ people[$0] }) else { return false }
            return key == .rivalry(near.id, far.id)
        }
    }

    // MARK: - Store

    func fetch<Model: PersistentModel>(_ type: Model.Type) -> [Model] {
        do {
            return try context.fetch(FetchDescriptor<Model>())
        } catch {
            Self.log.error("Fetch failed: \(error)")
            return []
        }
    }

    func save() {
        do {
            try context.save()
        } catch {
            Self.log.error("Save failed: \(error)")
        }
    }
}
