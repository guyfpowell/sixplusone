import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct GameSessionTests {
    let store: TestLibrary
    let eva: PlayerRef
    let sam: PlayerRef
    let settings: AppSettings

    init() throws {
        store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        eva = players[0]
        sam = players[1]
        settings = AppSettings(defaults: UserDefaults(suiteName: "GameSessionTests")!)
        settings.firstMove = .takeTurns
    }

    private var pair: Opponents { .pair(near: eva, far: sam) }

    private func session(
        _ opponents: Opponents? = nil, rules: Pile = Pile(), resume: SavedSnapshot? = nil,
        isTable: Bool = true, think: GameSession<Pile>.Think? = nil
    ) -> GameSession<Pile> {
        let session = GameSession(
            edition: 1, rules: rules,
            request: LaunchRequest(opponents: opponents ?? pair, isTable: isTable, resume: resume),
            library: store.library, settings: settings,
            // Takes one, at once.
            think: think ?? { _, _ in 1 }, seed: { 1 })
        session.begin()
        return session
    }

    @Test func turnsPassAndTheSameSideMayGoAgain() {
        let game = session()
        #expect(game.blackSeat == .near)
        #expect(game.seatToMove == .near)
        game.play(1)
        #expect(game.seatToMove == .far)
        game.play(3)
        #expect(game.seatToMove == .far)
        #expect(game.lastMove == 3)
        game.play(9)
        #expect(game.state.left == 8)
    }

    @Test func undoIsOneMoveForWhoeverJustMoved() {
        let game = session()
        #expect(!game.canUndo(.near))
        game.play(1)
        #expect(game.canUndo(.near))
        #expect(!game.canUndo(.far))
        game.play(2)
        // Once the other player moves it is too late.
        #expect(!game.canUndo(.near))
        #expect(game.canUndo(.far))
        game.undo()
        #expect(game.state.left == 11)
        #expect(game.lastMove == 1)
        #expect(!game.canUndo(.near) && !game.canUndo(.far))
        game.undo()
        #expect(game.state.left == 11)
    }

    @Test func undoAfterGoingAgainTakesBackOnlyTheLastMove() {
        let game = session()
        game.play(3)
        game.play(1)
        game.undo()
        #expect(game.state == Pile.State(left: 9, side: .black))
    }

    @Test func aWinIsLoggedOnceAndNothingMoreCanHappen() {
        let game = session(rules: Pile(start: 3))
        game.play(3)
        #expect(game.end == GameEnd(winner: .near, resigned: false))
        #expect(!game.isInteractive)
        #expect(!game.canUndo(.near))
        game.resign()
        #expect(store.library.history().count == 1)
        #expect(store.library.rivalry(eva, sam).firstWins == 1)
    }

    @Test func aDrawIsLogged() throws {
        let game = session(rules: Pile(start: 2, quiet: true))
        game.play(2)
        #expect(game.end == GameEnd(winner: nil, resigned: false))
        let result = try #require(game.result(info: EditionInfo.all()[0], drawReason: "Nothing left."))
        #expect(result.title == "Drawn")
        #expect(result.draws == 1)
        #expect(result.line == "Nothing left.")
    }

    @Test func thePlayerToMoveResigns() {
        let game = session()
        game.play(1)
        #expect(game.resigningSeat == .far)
        game.resign()
        #expect(game.end == GameEnd(winner: .near, resigned: true))
        #expect(store.library.history().first?.resigned == true)
        #expect(game.matchTitle == "Eva v Sam")
    }

    @Test func rematchKeepsSeatsAndPassesTheFirstMove() {
        let game = session(rules: Pile(start: 3))
        game.play(3)
        game.rematch()
        #expect(game.end == nil)
        #expect(game.state.left == 3)
        #expect(game.blackSeat == .far)
        #expect(game.seatToMove == .far)
        #expect(game.opponents == pair)
        game.play(3)
        game.rematch()
        #expect(game.blackSeat == .near)
    }

    @Test func savingAndResumingCarriesOn() throws {
        let game = session(isTable: false)
        game.play(2)
        game.save()
        let saved = try #require(store.library.savedGame(edition: 1, opponents: pair))

        let resumed = session(resume: saved)
        #expect(resumed.state == game.state)
        #expect(resumed.blackSeat == game.blackSeat)
        #expect(!resumed.isTable)
        #expect(store.library.savedGame(edition: 1, opponents: pair) != nil)
        // Finishing it discards the saved copy.
        resumed.resign()
        #expect(store.library.savedGame(edition: 1, opponents: pair) == nil)
    }

    @Test func aNewGameDiscardsTheSavedOneWithoutCountingIt() {
        session().save()
        #expect(store.library.savedGame(edition: 1, opponents: pair) != nil)
        _ = session()
        #expect(store.library.savedGame(edition: 1, opponents: pair) == nil)
        #expect(store.library.history().isEmpty)
    }

    @Test func nothingIsWrittenBeforeTheGameIsOnScreen() {
        session().save()
        _ = GameSession(edition: 1, rules: Pile(), request: LaunchRequest(opponents: pair, isTable: true),
                        library: store.library, settings: settings)
        #expect(store.library.savedGame(edition: 1, opponents: pair) != nil)
    }

    @Test func unreadableSavedStateStartsAfresh() {
        let saved = SavedSnapshot(edition: 1, opponents: pair, blackSeat: .far, isTable: true,
                                  state: Data([0]), savedAt: .now)
        #expect(session(resume: saved).state == Pile().initialState())
    }

    // MARK: - Solo

    @Test func undoTakesBackYourMoveAndTheReplyUntilYouMoveAgain() async {
        let game = session(.solo(.easy))
        #expect(!game.isTable)
        game.play(1)
        #expect(game.isThinking && game.isComputerTurn && !game.isInteractive)
        #expect(game.canUndo(.near))
        await game.thinking?.value
        #expect(game.state.left == 10)
        #expect(game.isInteractive)
        #expect(game.canUndo(.near) && !game.canUndo(.far))
        game.undo()
        #expect(game.state == Pile().initialState())
        #expect(game.lastMove == nil)
        #expect(game.isInteractive && !game.isThinking)
        #expect(!game.canUndo(.near))
    }

    @Test func onlyTheLatestExchangeCanBeTakenBack() async {
        let game = session(.solo(.medium))
        game.play(1)
        await game.thinking?.value
        game.play(2)
        await game.thinking?.value
        game.undo()
        #expect(game.state == Pile.State(left: 10, side: .black))
        #expect(!game.canUndo(.near))
    }

    @Test func undoTakesBackTheWholeReplyWhenTheComputerGoesAgain() async {
        // The computer takes three, which gives it another turn, then one.
        let game = session(.solo(.easy), think: { state, _ in state.left > 8 ? 3 : 1 })
        game.play(1)
        await game.thinking?.value
        await game.thinking?.value
        #expect(game.state == Pile.State(left: 7, side: .black))
        game.undo()
        #expect(game.state == Pile().initialState())
    }

    @Test func undoWhileItThinksStopsIt() async {
        let game = session(.solo(.medium))
        game.play(1)
        let thinking = game.thinking
        game.undo()
        await thinking?.value
        #expect(game.state == Pile().initialState())
        #expect(!game.isThinking)
    }

    @Test func thereIsNoUndoOnHard() async {
        let game = session(.solo(.hard))
        game.play(1)
        #expect(!game.canUndo(.near))
        await game.thinking?.value
        #expect(!game.canUndo(.near))
    }

    @Test func theComputerWaitsWhileTheMenuIsUp() async {
        let game = session(.solo(.easy))
        game.play(1)
        let first = game.thinking
        game.pause()
        #expect(!game.isThinking && !game.isInteractive)
        await first?.value
        #expect(game.state.left == 11)
        game.resume()
        await game.thinking?.value
        #expect(game.state.left == 10)
    }

    @Test func youResignEvenWhileItThinks() {
        let game = session(.solo(.easy))
        game.play(1)
        game.resign()
        #expect(game.end == GameEnd(winner: .far, resigned: true))
        #expect(!game.isThinking)
        #expect(store.library.soloRecord(.easy).losses == 1)
    }

    @Test func theComputerStartsEveryOtherGame() async throws {
        let game = session(.solo(.easy), rules: Pile(start: 3))
        game.play(3)
        let result = try #require(game.result(info: EditionInfo.all()[0], drawReason: nil))
        #expect(result.title == "You win")
        #expect(result.line == "Your record against Easy.")
        game.rematch()
        #expect(game.blackSeat == .far)
        await game.thinking?.value
        #expect(game.state.left == 2)
    }

    @Test func theRealComputerPlaysALegalMove() async {
        let game = GameSession(edition: 1, rules: Pile(), request: LaunchRequest(opponents: .solo(.easy), isTable: false),
                               library: store.library, settings: settings)
        game.begin()
        game.play(1)
        await game.thinking?.value
        #expect(game.state.left < 11)
    }
}
