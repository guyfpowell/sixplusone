import Foundation
import Observation
import SixPlusOneEngine

/// The choices on the sheet before a game, and what they add up to.
@Observable
final class PreGameModel {
    struct Pair: Equatable, Identifiable {
        let near: PlayerRef
        let far: PlayerRef
        /// "14–11", or nil before they have played.
        let record: String?

        var id: ContestKey { Opponents.pair(near: near, far: far).key }
        var title: String { "\(near.name) v \(far.name)" }
    }

    enum Selection: Hashable {
        case pair(ContestKey)
        /// Names typed in, for people who have not played yet.
        case typed
        case solo
    }

    static let recentLimit = 3

    let edition: EditionInfo
    /// Whether a game of this edition can be put by and picked up again.
    let isOwned: Bool

    private(set) var pairs: [Pair]
    var selection: Selection
    /// These two start on whatever was chosen last time.
    var level: Level { didSet { settings.level = level } }
    var isTable: Bool { didSet { settings.isTable = isTable } }
    /// Players already in the seats of the two-name form. An empty seat is a blank name box.
    private(set) var seatOne: PlayerRef?
    private(set) var seatTwo: PlayerRef?
    var firstName = ""
    var secondName = ""

    @ObservationIgnored private let library: Library
    @ObservationIgnored private let settings: AppSettings

    init(edition: EditionInfo, isOwned: Bool, library: Library) {
        self.edition = edition
        self.isOwned = isOwned
        self.library = library
        let settings = AppSettings(defaults: library.defaults)
        self.settings = settings
        level = settings.level
        isTable = settings.isTable
        let recent = library.rivalries().prefix(Self.recentLimit).map { rivalry in
            Pair(near: rivalry.first, far: rivalry.second,
                 record: "\(rivalry.firstWins)–\(rivalry.secondWins)")
        }
        pairs = recent
        selection = recent.first.map { .pair($0.id) } ?? .typed
        // Whoever exists is offered: the last pair to play, else the first two added.
        let seats = library.startingSeats()
        if recent.isEmpty {
            seatOne = seats.first
            seatTwo = seats.second
        } else if let near = seats.first, let far = seats.second {
            let key = Opponents.pair(near: near, far: far).key
            if let index = pairs.firstIndex(where: { $0.id == key }) {
                // Already listed: it keeps its own order of names and goes to the top.
                pairs.insert(pairs.remove(at: index), at: 0)
                selection = .pair(key)
            } else {
                choose(near: near, far: far)
            }
        }
    }

    /// With no rivalries to pick from, the two seats are filled in or typed instead.
    var isFirstTime: Bool { pairs.isEmpty }

    var isSolo: Bool { selection == .solo }

    // MARK: - Choosing

    /// Players picked on the Choose players sheet go to the top of the list, chosen.
    func choose(near: PlayerRef, far: PlayerRef) {
        let rivalry = library.rivalry(near, far)
        let played = rivalry.firstWins + rivalry.secondWins + rivalry.draws > 0
        let pair = Pair(near: near, far: far,
                        record: played ? "\(wins(rivalry, near))–\(wins(rivalry, far))" : nil)
        pairs.removeAll { $0.id == pair.id }
        pairs.insert(pair, at: 0)
        if pairs.count > Self.recentLimit + 1 { pairs.removeLast() }
        selection = .pair(pair.id)
    }

    /// What the Choose players sheet gave back. With no rivalries listed the seats stay as
    /// two names, whatever was picked; otherwise a full pair goes to the top of the list.
    func choose(first: PlayerRef?, second: PlayerRef?) {
        if pairs.isEmpty {
            seatOne = first
            seatTwo = second
            if first != nil { firstName = "" }
            if second != nil { secondName = "" }
            selection = .typed
        } else if let pair = PlayerPick.pair(first, second) {
            choose(near: pair.0, far: pair.1)
        }
    }

    /// The seats as they stand, for the Choose players sheet to start from.
    var seats: (first: PlayerRef?, second: PlayerRef?) {
        if let pair = selectedPair { return (pair.near, pair.far) }
        return (seatOne, seatTwo)
    }

    private func wins(_ rivalry: Rivalry, _ player: PlayerRef) -> Int {
        player.id == rivalry.first.id ? rivalry.firstWins : rivalry.secondWins
    }

    /// The two players on the top row, to start the Choose players sheet from.
    var selectedPair: Pair? {
        if case .pair(let key) = selection { pairs.first { $0.id == key } } else { nil }
    }

    /// "Medium: 7 won, 4 lost".
    func soloSummary(_ level: Level) -> String {
        let record = library.soloRecord(level)
        if record.wins + record.losses + record.draws == 0 { return "\(level.title): no games yet" }
        let drawn = record.draws > 0 ? ", \(record.draws) drawn" : ""
        return "\(level.title): \(record.wins) won, \(record.losses) lost\(drawn)"
    }

    // MARK: - Starting

    /// Who will play. Typed names are added as players if they are new.
    func opponents() throws -> Opponents {
        switch selection {
        case .solo:
            return .solo(level)
        case .pair:
            guard let pair = selectedPair else { throw PlayerNameError.empty }
            return .pair(near: pair.near, far: pair.far)
        case .typed:
            let first = seatOne?.name ?? firstName.trimmingCharacters(in: .whitespacesAndNewlines)
            let second = seatTwo?.name ?? secondName.trimmingCharacters(in: .whitespacesAndNewlines)
            if first.isEmpty || second.isEmpty { throw PlayerNameError.empty }
            if Library.nameKey(first) == Library.nameKey(second) { throw PlayerNameError.same }
            // Check both before adding either.
            for name in [first, second] where name.count > Library.nameLimit { throw PlayerNameError.tooLong }
            return .pair(near: try seatOne ?? library.playerNamed(first), far: try seatTwo ?? library.playerNamed(second))
        }
    }

    func request(_ opponents: Opponents) -> LaunchRequest {
        LaunchRequest(opponents: opponents, isTable: isTable && !opponents.isSolo, isFreeTry: !isOwned)
    }

    /// A game put by for these players, which Resume or New game is offered for.
    func savedGame(for opponents: Opponents) -> SavedSnapshot? {
        isOwned ? library.savedGame(edition: edition.number, opponents: opponents) : nil
    }
}
