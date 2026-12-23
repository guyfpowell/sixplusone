import Foundation

/// What the home screen shows, worked out from what is owned and what has been played.
struct HomeContent: Equatable {
    enum PlateKind: Equatable { case yourOne, lastPlayed }

    struct Plate: Equatable {
        let edition: EditionInfo
        let kind: PlateKind

        var caption: String { kind == .yourOne ? "Your One" : "Last played" }
    }

    enum Offer: Equatable {
        case allSeven, otherSix

        /// "Get the other six" followed by the price, or without the price until the App Store has given it.
        func title(price: String?) -> String {
            PriceWords.label(self == .allSeven ? "Get all seven" : "Get the other six", price: price)
        }
    }

    /// Your One, or once everything is owned the edition played last.
    let plate: Plate?
    /// The editions on the shelf, in order.
    let spines: [EditionInfo]
    /// Spines whose free game has been played and that are not owned.
    let locked: Set<Int>
    /// "Play one of each, free." before anything has been played.
    let showsTagline: Bool
    let footnote: String?
    let offer: Offer?

    static let tagline = "Play one of each, free.\nThen pick your One."

    init(access: Access, hasRivalry: Bool, lastPlayed: Int?, editions: [EditionInfo]) {
        func info(_ number: Int?) -> EditionInfo? { editions.first { $0.number == number } }

        if access.ownsAll {
            let last = info(lastPlayed)
            plate = last.map { Plate(edition: $0, kind: .lastPlayed) }
            spines = editions.filter { $0.number != last?.number }
            locked = []
            showsTagline = false
            footnote = nil
            offer = nil
        } else if let one = info(access.one) {
            plate = Plate(edition: one, kind: .yourOne)
            let others = editions.filter { $0.number != one.number }
            spines = others
            locked = Set(others.map(\.number)).intersection(access.used)
            showsTagline = false
            footnote = others.contains { !access.used.contains($0.number) } ? "One free game of each." : nil
            offer = .otherSix
        } else {
            plate = nil
            spines = editions
            locked = access.used
            showsTagline = !hasRivalry
            footnote = nil
            offer = .allSeven
        }
    }
}
