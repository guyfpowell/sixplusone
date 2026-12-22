import Foundation
import SixPlusOneEngine
import SwiftUI
import Testing
import UIKit
@testable import SixPlusOne

fileprivate struct Game: Identifiable { let id = 1 }

/// Hands the test the "leave" the game screen is given.
@MainActor fileprivate final class Exit { var leave: (() -> Void)? }

/// Stands in for the home screen: it owns the game being played, as `HomeView` does.
fileprivate struct Probe: View {
    let exit: Exit
    @State private var game: Game? = Game()

    var body: some View {
        Color.clear.background(GamePresenter(item: game) { _ in
            Color.clear.onAppear { exit.leave = { game = nil } }
        })
    }
}

@MainActor
struct DoneTests {
    /// Waits for the main run loop until something is true, for up to two seconds.
    private func wait(until done: () -> Bool) async {
        for _ in 0 ..< 200 where !done() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func doneAtTheEndOfAGameReturnsToTheHomeScreen() async {
        let exit = Exit()
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        guard let scene else { Issue.record("The test app has no window scene"); return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Probe(exit: exit))
        window.makeKeyAndVisible()
        await wait { window.rootViewController?.presentedViewController != nil && exit.leave != nil }
        #expect(window.rootViewController?.presentedViewController != nil, "the game is on screen")

        exit.leave?()
        await wait { window.rootViewController?.presentedViewController == nil }
        #expect(window.rootViewController?.presentedViewController == nil, "Done closed the game")
    }
}

struct DoneRecordTests {
    let store: TestLibrary
    let eva: PlayerRef
    let sam: PlayerRef
    let settings: AppSettings

    init() throws {
        store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        eva = players[0]
        sam = players[1]
        settings = AppSettings(defaults: UserDefaults(suiteName: "DoneRecordTests")!)
        settings.firstMove = .takeTurns
    }

    private var opponents: Opponents { .pair(near: eva, far: sam) }

    private func session(rules: Pile = Pile(), resume: SavedSnapshot? = nil) -> GameSession<Pile> {
        let request = LaunchRequest(opponents: opponents, isTable: true, resume: resume)
        let session = GameSession(edition: 1, rules: rules, request: request, library: store.library,
                                  settings: settings, think: { _, _ in 1 }, seed: { 1 })
        session.begin()
        return session
    }

    @Test func aWinIsRecordedAndNothingIsLeftSaved() {
        let game = session(rules: Pile(start: 3))
        game.play(1)
        game.save()
        let resumed = session(rules: Pile(start: 3), resume: store.library.savedGame(edition: 1, opponents: opponents))
        resumed.play(2)
        #expect(resumed.end != nil)
        #expect(store.library.history().count == 1)
        #expect(store.library.savedGame(edition: 1, opponents: opponents) == nil)
    }

    @Test func resigningIsRecordedAndNothingIsLeftSaved() {
        let game = session()
        game.play(1)
        game.save()
        let resumed = session(resume: store.library.savedGame(edition: 1, opponents: opponents))
        resumed.resign()
        #expect(store.library.history().count == 1)
        #expect(store.library.savedGame(edition: 1, opponents: opponents) == nil)
    }

    @Test func aFreeGameIsRecordedAndNothingIsLeftSaved() {
        var request = LaunchRequest(opponents: opponents, isTable: true)
        request.isFreeTry = true
        let game = GameSession(edition: 1, rules: Pile(start: 3), request: request, library: store.library,
                               settings: settings, think: { _, _ in 1 }, seed: { 1 })
        game.begin()
        game.play(3)
        #expect(game.end != nil)
        #expect(store.library.history().count == 1)
        #expect(store.library.savedGame(edition: 1, opponents: opponents) == nil)
    }

    @Test func aGamePutByForTheDuoStaysSavedUntilItIsPlayedOn() {
        let game = session()
        game.play(1)
        game.save()
        #expect(store.library.savedGame(edition: 1, opponents: opponents) != nil)
    }
}
