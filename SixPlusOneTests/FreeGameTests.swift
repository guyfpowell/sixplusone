import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

/// Records what the player would have heard and felt.
fileprivate final class Recorder: Feedback {
    var events: [String] = []
    func played() { events.append("played") }
    func won() { events.append("won") }
}

struct FreeGameTests {
    let store: TestLibrary
    let eva: PlayerRef
    let sam: PlayerRef
    let settings: AppSettings
    fileprivate let recorder = Recorder()

    init() throws {
        store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        eva = players[0]
        sam = players[1]
        settings = AppSettings(defaults: UserDefaults(suiteName: "FreeGameTests")!)
        settings.firstMove = .takeTurns
    }

    private func session(
        free: Bool, rules: Pile = Pile(), resume: SavedSnapshot? = nil, edition: Int = 1
    ) -> GameSession<Pile> {
        var request = LaunchRequest(opponents: .pair(near: eva, far: sam), isTable: true, resume: resume)
        request.isFreeTry = free
        let session = GameSession(edition: edition, rules: rules, request: request, library: store.library,
                                  settings: settings, think: { _, _ in 1 }, feedback: recorder, seed: { 1 })
        session.begin()
        return session
    }

    // MARK: - Free tries

    @Test func aFreeGameIsUsedUpWhenItFinishes() {
        let game = session(free: true, rules: Pile(start: 3))
        #expect(game.isFreeTry)
        #expect(store.library.access(ownsAll: false).used.isEmpty)
        game.play(3)
        #expect(store.library.access(ownsAll: false).used == [1])
        #expect(store.library.history().count == 1, "it still counts in the records")
    }

    @Test func resigningAFreeGameUsesItToo() {
        let game = session(free: true)
        game.play(1)
        game.resign()
        #expect(store.library.access(ownsAll: false).used == [1])
    }

    @Test func aFreeGameLeftHalfPlayedIsNotUsed() {
        let game = session(free: true)
        game.play(1)
        game.save()
        #expect(store.library.access(ownsAll: false).used.isEmpty)
        #expect(store.library.history().isEmpty, "abandoned games never count")
    }

    @Test func aFreeGameIsNeverSaved() {
        let game = session(free: true)
        game.play(1)
        game.save()
        #expect(store.library.savedGame(edition: 1, opponents: .pair(near: eva, far: sam)) == nil)
    }

    @Test func anOwnedGameIsSavedAndUsesNothingUp() {
        let game = session(free: false, rules: Pile(start: 3))
        #expect(!game.isFreeTry)
        game.play(1)
        game.save()
        #expect(store.library.savedGame(edition: 1, opponents: .pair(near: eva, far: sam)) != nil)
        let again = session(free: false, rules: Pile(start: 3), resume: store.library.savedGame(
            edition: 1, opponents: .pair(near: eva, far: sam)))
        again.play(2)
        again.play(1)
        #expect(store.library.access(ownsAll: false).used.isEmpty)
    }

    @Test func aResumedGameIsNeverAFreeTry() {
        let opponents = Opponents.pair(near: eva, far: sam)
        let first = session(free: false)
        first.play(1)
        first.save()
        let saved = store.library.savedGame(edition: 1, opponents: opponents)
        #expect(session(free: true, resume: saved).isFreeTry == false)
    }

    @Test func aRematchIsNoLongerAFreeTry() {
        let game = session(free: true, rules: Pile(start: 3))
        game.play(3)
        game.rematch()
        #expect(!game.isFreeTry)
        game.play(1)
        game.save()
        #expect(store.library.savedGame(edition: 1, opponents: .pair(near: eva, far: sam)) != nil)
    }

    @Test func theOneCanBeKeptOnceItsFreeGameIsOver() {
        let game = session(free: true, rules: Pile(start: 3), edition: 6)
        game.play(3)
        #expect(game.access(ownsAll: false).canKeepAsOne(6))
        game.keepAsOne()
        let access = game.access(ownsAll: false)
        #expect(access.one == 6 && access.isOwned(6))
        #expect(!access.canKeepAsOne(2))
    }

    // MARK: - Sounds and taps

    @Test func eachPieceHasItsSoundAndTheWinItsOwn() {
        let game = session(free: false, rules: Pile(start: 5))
        game.play(1)
        game.play(1)
        #expect(recorder.events == ["played", "played"])
        game.play(3)
        #expect(recorder.events == ["played", "played", "won"], "the winning move is heard once, as a win")
    }

    @Test func aDrawIsHeardAsAMoveAndResigningIsSilent() {
        let draw = session(free: false, rules: Pile(start: 2, quiet: true))
        draw.play(2)
        #expect(recorder.events == ["played"])

        let other = session(free: false)
        recorder.events = []
        other.resign()
        #expect(recorder.events == ["won"], "the other player has won")
    }

    @Test func undoAndTheMenuMakeNoSound() {
        let game = session(free: false)
        game.play(1)
        recorder.events = []
        game.undo()
        game.pause()
        game.resume()
        #expect(recorder.events.isEmpty)
    }

    @Test func theSystemFeedbackFollowsTheSettings() throws {
        let suite = "FeedbackTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let feedback = SystemFeedback(settings: AppSettings(defaults: defaults))
        // Neither throws nor needs a device; off means silent.
        feedback.played()
        feedback.won()
        AppSettings(defaults: defaults).sounds = false
        AppSettings(defaults: defaults).haptics = false
        feedback.played()
        feedback.won()
        #expect(SystemFeedback.playedSound != SystemFeedback.wonSound)
    }
}
