import Foundation
import SixPlusOneEngine
import SwiftUI
import Testing
import UIKit
@testable import SixPlusOne

/// Hands the test the "leave" the game screen is given.
@MainActor fileprivate final class Exit { var leave: (() -> Void)? }

/// Stands in for the home screen: it owns the game being played, as `HomeView` does.
fileprivate struct Probe: View {
    let exit: Exit
    let library: Library
    let model: AppModel
    let request: LaunchRequest
    @State private var game: LaunchRequest?

    var body: some View {
        Color.clear
            .fullScreenCover(item: $game) { request in
                Catalogue.built[0].makeScreen(request, library) { game = nil }
            }
            .onAppear { game = request; exit.leave = { game = nil } }
            .environment(model)
    }
}

@MainActor
@Suite(.serialized) struct GameCoverTests {
    /// Waits for the main run loop until something is true, for up to five seconds.
    private func wait(until done: () -> Bool) async {
        for _ in 0 ..< 500 where !done() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    /// A game on screen over a stand-in for the home screen.
    private func open(_ exit: Exit) async throws -> (UIWindow, AppModel) {
        let store = try TestLibrary()
        let model = AppModel(makeContainer: { _ in try Store.inMemory() })
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let request = LaunchRequest(opponents: .solo(.easy), isTable: false)
        window.rootViewController = UIHostingController(rootView: Probe(
            exit: exit, library: store.library, model: model, request: request))
        window.makeKeyAndVisible()
        await wait { window.rootViewController?.presentedViewController?.isBeingPresented == false && exit.leave != nil }
        return (window, model)
    }

    @Test func leavingReturnsToTheHomeScreen() async throws {
        let exit = Exit()
        let (window, _) = try await open(exit)
        #expect(window.rootViewController?.presentedViewController != nil, "the game is on screen")
        exit.leave?()
        await wait { window.rootViewController?.presentedViewController == nil }
        #expect(window.rootViewController?.presentedViewController == nil, "leaving closed the game")
    }

    /// SwiftUI has to pass the request up from inside the cover for Apple to see it.
    @Test func aGameAsksForTheScreenToStayAsItIsUnlessTheDuoIsClosed() async throws {
        guard #available(iOS 26.0, *) else { return }
        func isLocked(_ window: UIWindow) -> Bool {
            var controller = window.rootViewController
            while let shown = controller?.presentedViewController { controller = shown }
            while let child = controller?.childForInterfaceOrientationLock { controller = child }
            return controller?.prefersInterfaceOrientationLocked ?? false
        }
        let exit = Exit()
        let (window, model) = try await open(exit)
        await wait { isLocked(window) }
        #expect(isLocked(window))
        model.isDuoClosed = true
        await wait { !isLocked(window) }
        #expect(!isLocked(window))
        #expect(window.rootViewController?.presentedViewController != nil, "the game is still there")
        exit.leave?()
        await wait { window.rootViewController?.presentedViewController == nil }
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
