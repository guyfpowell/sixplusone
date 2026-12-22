import SixPlusOneEngine
import SwiftUI

/// How a game is to begin.
struct LaunchRequest: Identifiable {
    let id = UUID()
    var opponents: Opponents
    var isTable: Bool
    /// Carry on from this saved game, or start afresh if nil.
    var resume: SavedSnapshot?
    /// Played without owning the edition: never saved, and used up when it finishes.
    var isFreeTry = false
}

/// An edition that can be played, with its types hidden.
struct PlayableEdition: Identifiable {
    let info: EditionInfo
    let makeScreen: (LaunchRequest, Library, @escaping () -> Void) -> AnyView
    /// Who is to move in a saved game, if it can be read.
    let seatToMove: (SavedSnapshot) -> Seat?

    var id: Int { info.number }

    init<Edition: GameEdition>(_ edition: Edition) {
        info = edition.info
        seatToMove = { saved in
            guard let state = try? JSONDecoder().decode(Edition.Rules.State.self, from: saved.state) else { return nil }
            let side = edition.rules.sideToMove(in: state)
            return side == .black ? saved.blackSeat : saved.blackSeat.other
        }
        makeScreen = { request, library, leave in
            AnyView(GameHost(edition: edition, request: request, library: library, leave: leave))
        }
    }
}

enum Catalogue {
    /// Steps 1 to 7 each add their edition here.
    static let built: [PlayableEdition] = [
        PlayableEdition(FourInARowEdition()),
        PlayableEdition(DotsAndBoxesEdition()),
        PlayableEdition(MancalaEdition()),
        PlayableEdition(ReversiEdition()),
        PlayableEdition(NineMensMorrisEdition()),
        PlayableEdition(DraughtsEdition()),
        PlayableEdition(HexEdition()),
    ]

    static func playable(_ number: Int) -> PlayableEdition? {
        built.first { $0.info.number == number }
    }
}

/// Holds the session for as long as the game screen is up.
private struct GameHost<Edition: GameEdition>: View {
    @State private var session: GameSession<Edition.Rules>
    let edition: Edition
    let leave: () -> Void

    init(edition: Edition, request: LaunchRequest, library: Library, leave: @escaping () -> Void) {
        self.edition = edition
        self.leave = leave
        _session = State(initialValue: GameSession(
            edition: edition.info.number, rules: edition.rules, request: request, library: library))
    }

    var body: some View {
        GameScreen(edition: edition, session: session, leave: leave)
    }
}
