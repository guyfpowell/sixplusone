import SwiftUI

/// How a game is to begin.
struct LaunchRequest: Identifiable {
    let id = UUID()
    var opponents: Opponents
    var isTable: Bool
    /// Carry on from this saved game, or start afresh if nil.
    var resume: SavedSnapshot?
}

/// An edition that can be played, with its types hidden.
struct PlayableEdition: Identifiable {
    let info: EditionInfo
    let makeScreen: (LaunchRequest, Library, @escaping () -> Void) -> AnyView

    var id: Int { info.number }

    init<Edition: GameEdition>(_ edition: Edition) {
        info = edition.info
        makeScreen = { request, library, leave in
            AnyView(GameHost(edition: edition, request: request, library: library, leave: leave))
        }
    }
}

enum Catalogue {
    /// Steps 1 to 7 each add their edition here.
    static let built: [PlayableEdition] = []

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
