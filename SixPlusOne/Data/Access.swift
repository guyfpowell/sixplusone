import SwiftData
import Foundation

/// Which editions can be played: the One, every edition once they are all bought,
/// and one free game of each of the rest.
struct Access: Equatable {
    var ownsAll = false
    /// The edition kept for good, once chosen.
    var one: Int?
    /// Editions whose free game has been played.
    var used: Set<Int> = []

    func isOwned(_ edition: Int) -> Bool {
        ownsAll || one == edition
    }

    /// Owned, or its free game is still to play.
    func canPlay(_ edition: Int) -> Bool {
        isOwned(edition) || !used.contains(edition)
    }

    /// Played as a free game, which is used up when it finishes and is never saved.
    func isFreeTry(_ edition: Int) -> Bool {
        !isOwned(edition)
    }

    /// After a free game, one edition can be kept for good. Once, and only until all are bought.
    func canKeepAsOne(_ edition: Int) -> Bool {
        !ownsAll && one == nil && used.contains(edition)
    }

    /// Editions still to be bought.
    func locked(among editions: [Int]) -> [Int] {
        editions.filter { !isOwned($0) }
    }
}

extension Library {
    func access(ownsAll: Bool) -> Access {
        let rows = fetch(Ownership.self)
        let one = rows.filter { $0.kind == Ownership.one }
            .min { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }?.edition
        let used = Set(rows.filter { $0.kind == Ownership.used }.map(\.edition))
        return Access(ownsAll: ownsAll, one: one, used: used)
    }

    /// Called when a free game finishes. Safe to call twice.
    func markFreeGameUsed(_ edition: Int) {
        guard !fetch(Ownership.self).contains(where: { $0.kind == Ownership.used && $0.edition == edition }) else { return }
        context.insert(Ownership(kind: Ownership.used, edition: edition, date: now()))
        save()
    }

    /// Keeps an edition for good. False if one has been chosen already: the choice is final.
    @discardableResult
    func keepAsOne(_ edition: Int) -> Bool {
        guard access(ownsAll: false).one == nil else { return false }
        context.insert(Ownership(kind: Ownership.one, edition: edition, date: now()))
        save()
        return true
    }

    // MARK: - Reading for the screens

    func player(named name: String) -> PlayerRef? {
        let key = Self.nameKey(name)
        return players().first { Self.nameKey($0.name) == key }
    }

    /// The player with this name, added if there is none yet.
    func playerNamed(_ name: String) throws -> PlayerRef {
        if let existing = player(named: name) { return existing }
        return try addPlayer(name)
    }

    /// How many finished games the player has been in.
    func gameCount(of player: PlayerRef) -> Int {
        history().filter { game in
            guard case .pair(let black, let white) = game.contest else { return false }
            return black.id == player.id || white.id == player.id
        }.count
    }

    /// The edition most recently finished, in any kind of game.
    func lastPlayedEdition() -> Int? {
        history().last?.edition
    }

    /// The pair who played most recently.
    func currentRivalry() -> Rivalry? {
        rivalries().first
    }
}

/// "Today", "Yesterday" and the like, for rivalries and saved games.
enum RelativeDate {
    private static func days(from date: Date, to now: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
    }

    private static func month(_ date: Date, now: Date, calendar: Calendar) -> String {
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_GB")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = sameYear ? "MMMM" : "MMMM yyyy"
        return formatter.string(from: date)
    }

    /// When a pair last played: Today, Yesterday, This week, Last week, In June.
    static func lastPlayed(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        switch days(from: date, to: now, calendar: calendar) {
        case ..<1: return "Today"
        case 1: return "Yesterday"
        case 2..<7: return "This week"
        case 7..<14: return "Last week"
        default: return "In \(month(date, now: now, calendar: calendar))"
        }
    }

    /// When a game was put by: just now, today, yesterday, on Tuesday, on 3 March.
    static func saved(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        if now.timeIntervalSince(date) < 120 { return "just now" }
        switch days(from: date, to: now, calendar: calendar) {
        case ..<1: return "today"
        case 1: return "yesterday"
        case 2..<7:
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = Locale(identifier: "en_GB")
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "EEEE"
            return "on \(formatter.string(from: date))"
        default:
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = Locale(identifier: "en_GB")
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "d MMMM"
            return "on \(formatter.string(from: date))"
        }
    }
}
