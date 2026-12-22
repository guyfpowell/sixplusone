import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

/// The ways out of the sheets and pages, and what each leaves behind.
struct DoneButtonTests {
    let store: TestLibrary
    let eva: PlayerRef
    let sam: PlayerRef
    let settings: AppSettings

    init() throws {
        store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        eva = players[0]
        sam = players[1]
        settings = AppSettings(defaults: UserDefaults(suiteName: "DoneButtonTests-\(UUID().uuidString)")!)
        settings.firstMove = .takeTurns
    }

    private func freeGame(_ opponents: Opponents, isTable: Bool, rules: Pile) -> GameSession<Pile> {
        var request = LaunchRequest(opponents: opponents, isTable: isTable)
        request.isFreeTry = true
        let game = GameSession(edition: 1, rules: rules, request: request, library: store.library,
                               settings: settings, think: { _, _ in 1 }, seed: { 1 })
        game.begin()
        return game
    }

    private var access: Access { store.library.access(ownsAll: false) }

    // MARK: - The end-of-trial sheet

    @Test(arguments: [true, false])
    func aFreeGameWonLeavesTheEditionLocked(isTable: Bool) {
        let game = freeGame(.pair(near: eva, far: sam), isTable: isTable, rules: Pile(start: 1))
        game.play(1)
        #expect(game.end?.winner == game.seat(of: .black))
        #expect(!access.canPlay(1), "locked on the home screen")
        #expect(!access.isOwned(1))
        #expect(store.library.history().count == 1)
    }

    @Test(arguments: [true, false])
    func aFreeGameDrawnLeavesTheEditionLocked(isTable: Bool) {
        let game = freeGame(.pair(near: eva, far: sam), isTable: isTable, rules: Pile(start: 1, quiet: true))
        game.play(1)
        #expect(game.end != nil && game.end?.winner == nil)
        #expect(!access.canPlay(1))
    }

    @Test(arguments: [true, false])
    func aFreeGameResignedLeavesTheEditionLocked(isTable: Bool) {
        let game = freeGame(.pair(near: eva, far: sam), isTable: isTable, rules: Pile())
        game.resign()
        #expect(game.end?.resigned == true)
        #expect(!access.canPlay(1))
    }

    @Test(arguments: Level.allCases)
    func aSoloFreeGameLeavesTheEditionLocked(level: Level) {
        let game = freeGame(.solo(level), isTable: false, rules: Pile())
        game.resign()
        #expect(game.end?.winner == .far)
        #expect(!access.canPlay(1))
        #expect(store.library.soloRecord(level).losses == 1)
    }

    @Test func leavingAFreeGameFromTheMenuDoesNotSpendIt() {
        let game = freeGame(.pair(near: eva, far: sam), isTable: true, rules: Pile())
        game.play(1)
        game.save()
        #expect(access.canPlay(1))
        #expect(store.library.savedGame(edition: 1, opponents: .pair(near: eva, far: sam)) == nil)
    }

    // MARK: - The sheet's own buttons

    @Test func keepingTheGameKeepsItAndGoesHome() {
        let game = freeGame(.pair(near: eva, far: sam), isTable: true, rules: Pile(start: 1))
        game.play(1)
        var home = 0
        var keptBeforeLeaving = false
        let exits = FreeGameExits(keepAsOne: { game.keepAsOne() },
                                  leave: { keptBeforeLeaving = access.isOwned(1); home += 1 })
        exits.keep()
        #expect(home == 1)
        #expect(keptBeforeLeaving, "the game is the One by the time the home screen shows")
        #expect(access.isOwned(1) && access.canPlay(1))
    }

    @Test func aCompletedPurchaseGoesHome() {
        var home = 0
        FreeGameExits(keepAsOne: {}, leave: { home += 1 }).bought()
        #expect(home == 1)
    }

    @Test func aCancelledPurchaseLeavesTheGameWhereItWas() {
        // Nothing in the exits runs until the purchase completes: the sheet stays up.
        var home = 0
        _ = FreeGameExits(keepAsOne: {}, leave: { home += 1 })
        #expect(home == 0)
    }

    // MARK: - The pages

    @Test func chooseDoneWithBothSeatsFilledChangesThePlayers() {
        let pair = PlayerPick.pair(eva, sam)
        #expect(pair?.0 == eva && pair?.1 == sam)
    }

    @Test func chooseDoneWithASeatEmptyChangesNothingAndStillCloses() {
        #expect(PlayerPick.pair(eva, nil) == nil)
        #expect(PlayerPick.pair(nil, sam) == nil)
        #expect(PlayerPick.pair(nil, nil) == nil)
    }

    @Test func aPageThatAsksForThePurchaseOpensItOnceAfterClosing() {
        var handoff = Handoff()
        let beforeAsking = handoff.take()
        handoff.ask()
        let afterClosing = handoff.take()
        let again = handoff.take()
        #expect(!beforeAsking, "nothing was asked for")
        #expect(afterClosing, "the page has closed, so the purchase opens")
        #expect(!again, "and only once")
    }
}

/// How much of a screen a sheet may use, so that nothing rises under the status bar.
struct SheetRoomTests {
    private let screens: [(String, CGFloat, CGFloat)] = [
        ("iPhone SE", 667, 20), ("iPhone 17", 874, 62), ("iPhone Pro Max", 956, 62), ("iPad", 1180, 24),
    ]

    @Test func theSheetAlwaysStartsBelowTheStatusBar() {
        for (name, height, top) in screens {
            let room = SheetRoom.contentHeight(available: height, top: top, bottom: 34)
            let sheetHeight = room + SheetRoom.handle + 34 + SheetRoom.belowContent
            #expect(height - sheetHeight >= top, "\(name)")
        }
    }

    @Test func theEndOfTrialSheetFitsOnTheSmallestPhone() {
        let room = SheetRoom.contentHeight(available: 667, top: 20, bottom: 0)
        #expect(room >= 400, "its 400 point panel needs no scrolling on the SE")
    }

    @Test func aSheetTurnedToTheSideOfASmallPhoneIsGivenWhatTheWidthAllows() {
        #expect(SheetRoom.contentHeight(available: 375, top: 0, bottom: 0) > 300)
    }

    @Test func noRoomNeverGoesNegative() {
        #expect(SheetRoom.contentHeight(available: 10, top: 50, bottom: 50) == 0)
    }
}

/// Whose turn it is, shown by the name and a counter.
struct TurnMarkTests {
    private func end(_ winner: Seat?) -> GameEnd { GameEnd(winner: winner, resigned: false) }

    @Test func thePlayerToMoveHasTheCounterAndFullInk() {
        let mark = TurnMark.of(.near, toMove: .near, end: nil)
        #expect(mark.showsCounter && mark.isEmphasised)
    }

    @Test func theWaitingPlayerHasNeither() {
        let mark = TurnMark.of(.far, toMove: .near, end: nil)
        #expect(!mark.showsCounter && !mark.isEmphasised)
    }

    @Test func exactlyOnePlayerHasTheCounterWhileTheGameIsOn() {
        for toMove in [Seat.near, .far] {
            let marks = [Seat.near, .far].map { TurnMark.of($0, toMove: toMove, end: nil) }
            #expect(marks.filter(\.showsCounter).count == 1)
            #expect(marks[toMove == .near ? 0 : 1].showsCounter)
        }
    }

    @Test func inSoloTheComputerGetsTheCounterOnItsMove() {
        // The computer sits far, and is to move while it thinks.
        #expect(TurnMark.of(.far, toMove: .far, end: nil).showsCounter)
        #expect(!TurnMark.of(.near, toMove: .far, end: nil).showsCounter)
    }

    @Test func whenTheGameIsOverNeitherShowsTheCounter() {
        for result in [end(.near), end(.far), end(nil)] {
            for seat in [Seat.near, .far] {
                #expect(!TurnMark.of(seat, toMove: .near, end: result).showsCounter)
            }
        }
    }

    @Test func theWinnerStaysInFullInkAndTheOtherFades() {
        #expect(TurnMark.of(.near, toMove: .far, end: end(.near)).isEmphasised)
        #expect(!TurnMark.of(.far, toMove: .far, end: end(.near)).isEmphasised)
    }

    @Test func aDrawKeepsBothInFullInk() {
        #expect(TurnMark.of(.near, toMove: .near, end: end(nil)).isEmphasised)
        #expect(TurnMark.of(.far, toMove: .near, end: end(nil)).isEmphasised)
    }

    @Test func theTimingsAreAQuarterOfASecondAndAThirtyFivePerCentName() {
        #expect(TurnMark.duration == 0.25)
        #expect(TurnMark.nameOpacity == 0.35)
    }
}
