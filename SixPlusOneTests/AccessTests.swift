import Foundation
import SixPlusOneEngine
import SwiftData
import Testing
@testable import SixPlusOne

struct AccessRuleTests {
    @Test func aFreshInstallCanPlayEveryEditionOnce() {
        let access = Access()
        #expect((1...7).allSatisfy(access.canPlay))
        #expect((1...7).allSatisfy(access.isFreeTry))
        #expect((1...7).allSatisfy { !access.isOwned($0) })
    }

    @Test func aUsedGameLocksItsEditionUntilItIsOwned() {
        var access = Access(used: [2, 5])
        #expect(!access.canPlay(2) && !access.canPlay(5))
        #expect(access.canPlay(1))
        access.one = 5
        #expect(access.canPlay(5) && access.isOwned(5) && !access.isFreeTry(5))
        #expect(!access.canPlay(2))
        access.ownsAll = true
        #expect((1...7).allSatisfy(access.canPlay))
        #expect((1...7).allSatisfy(access.isOwned))
    }

    @Test func theOneCanBeKeptOnceAfterItsFreeGameAndNeverAfterBuyingAll() {
        #expect(!Access().canKeepAsOne(3), "its free game has not been played")
        #expect(Access(used: [3]).canKeepAsOne(3))
        #expect(!Access(one: 6, used: [3, 6]).canKeepAsOne(3), "the choice is final")
        #expect(!Access(ownsAll: true, used: [3]).canKeepAsOne(3))
    }

    @Test func lockedEditionsAreTheOnesNotOwned() {
        #expect(Access(one: 4).locked(among: Array(1...7)) == [1, 2, 3, 5, 6, 7])
        #expect(Access(ownsAll: true).locked(among: Array(1...7)).isEmpty)
    }
}

struct OwnershipStoreTests {
    let store: TestLibrary

    init() throws { store = try TestLibrary() }

    @Test func nothingIsUsedOrKeptToBeginWith() {
        #expect(store.library.access(ownsAll: false) == Access())
        #expect(store.library.access(ownsAll: true).ownsAll)
    }

    @Test func aUsedFreeGameIsRememberedOnce() {
        store.library.markFreeGameUsed(3)
        store.library.markFreeGameUsed(3)
        store.library.markFreeGameUsed(6)
        #expect(store.library.access(ownsAll: false).used == [3, 6])
        #expect(store.library.fetch(Ownership.self).count == 2)
    }

    @Test func theOneIsKeptOnceAndForGood() {
        #expect(store.library.keepAsOne(6))
        #expect(!store.library.keepAsOne(2))
        #expect(store.library.access(ownsAll: false).one == 6)
    }

    @Test func ifTwoDevicesKeepDifferentOnesTheEarliestStands() {
        store.library.context.insert(Ownership(kind: Ownership.one, edition: 4, date: Date(timeIntervalSince1970: 200)))
        store.library.context.insert(Ownership(kind: Ownership.one, edition: 2, date: Date(timeIntervalSince1970: 100)))
        #expect(store.library.access(ownsAll: false).one == 2)
    }

    @Test func deletingAPlayerLeavesFreeGamesAndTheOneAlone() throws {
        let players = try store.players("Eva", "Sam")
        store.game(players[0], players[1], winner: players[0])
        store.library.markFreeGameUsed(1)
        store.library.keepAsOne(1)
        store.library.deletePlayer(players[0])
        let access = store.library.access(ownsAll: false)
        #expect(access.used == [1] && access.one == 1)
    }
}

struct LibraryReadingTests {
    let store: TestLibrary

    init() throws { store = try TestLibrary() }

    @Test func playersAreFoundOrAddedByName() throws {
        let eva = try store.library.addPlayer("Eva")
        #expect(try store.library.playerNamed(" eva ") == eva)
        let sam = try store.library.playerNamed("Sam")
        #expect(store.library.players() == [eva, sam])
        #expect(store.library.player(named: "SAM") == sam)
        #expect(store.library.player(named: "Tom") == nil)
    }

    @Test func gamesAreCountedPerPlayer() throws {
        let p = try store.players("Eva", "Sam", "Tom")
        store.game(p[0], p[1], winner: p[0])
        store.game(p[1], p[0], winner: nil)
        store.game(p[1], p[2], winner: p[2])
        store.soloGame(.easy, winner: .near)
        #expect(store.library.gameCount(of: p[0]) == 2)
        #expect(store.library.gameCount(of: p[1]) == 3)
        #expect(store.library.gameCount(of: p[2]) == 1)
    }

    @Test func theLastEditionAndTheCurrentRivalryAreTheMostRecent() throws {
        #expect(store.library.lastPlayedEdition() == nil)
        #expect(store.library.currentRivalry() == nil)
        let p = try store.players("Eva", "Sam", "Tom")
        store.game(p[0], p[1], winner: p[0], edition: 2)
        store.game(p[1], p[2], winner: p[2], edition: 7)
        #expect(store.library.lastPlayedEdition() == 7)
        #expect(store.library.currentRivalry()?.first.name == "Sam")
        store.soloGame(.hard, winner: .near, edition: 3)
        #expect(store.library.lastPlayedEdition() == 3)
        #expect(store.library.currentRivalry()?.first.name == "Sam", "a solo game is nobody's rivalry")
    }

    @Test func sameNamesHaveClearWords() {
        #expect(PlayerNameError.same.localizedDescription == "Two different names")
    }
}

struct HomeContentTests {
    let editions = EditionInfo.all(region: nil)

    private func content(_ access: Access, rivalry: Bool = false, last: Int? = nil) -> HomeContent {
        HomeContent(access: access, hasRivalry: rivalry, lastPlayed: last, editions: editions)
    }

    @Test func firstLaunchShowsAllSevenAndTheInvitation() {
        let home = content(Access())
        #expect(home.plate == nil)
        #expect(home.spines.map(\.number) == Array(1...7))
        #expect(home.showsTagline)
        #expect(home.offer == .allSeven)
        #expect(home.locked.isEmpty && home.footnote == nil)
        #expect(HomeContent.tagline == "Play one of each, free.\nThen pick your One.")
    }

    @Test func usedFreeGamesAreLockedAndARivalryReplacesTheInvitation() {
        let home = content(Access(used: [1, 4]), rivalry: true)
        #expect(home.locked == [1, 4])
        #expect(!home.showsTagline)
    }

    @Test func yourOneIsPulledFromTheShelf() {
        let home = content(Access(one: 3, used: [3, 6]), rivalry: true)
        #expect(home.plate == HomeContent.Plate(edition: editions[2], kind: .yourOne))
        #expect(home.plate?.caption == "Your One")
        #expect(home.spines.map(\.number) == [1, 2, 4, 5, 6, 7])
        #expect(home.locked == [6], "the One's own used game is not a lock")
        #expect(home.footnote == "One free game of each.")
        #expect(home.offer == .otherSix)
        #expect(!home.showsTagline)
    }

    @Test func theFootnoteGoesOnceEveryFreeGameIsUsed() {
        let home = content(Access(one: 3, used: Set(1...7)))
        #expect(home.footnote == nil)
        #expect(home.locked == [1, 2, 4, 5, 6, 7])
    }

    @Test func onceEverythingIsOwnedTheEditionPlayedLastIsThePlate() {
        let home = content(Access(ownsAll: true, one: 3, used: [1]), rivalry: true, last: 7)
        #expect(home.plate == HomeContent.Plate(edition: editions[6], kind: .lastPlayed))
        #expect(home.plate?.caption == "Last played")
        #expect(home.spines.map(\.number) == [1, 2, 3, 4, 5, 6])
        #expect(home.locked.isEmpty && home.offer == nil && home.footnote == nil)
    }

    @Test func withNothingPlayedYetTheWholeShelfStandsOwned() {
        let home = content(Access(ownsAll: true))
        #expect(home.plate == nil)
        #expect(home.spines.count == 7)
    }

    @Test func offerWordsCarryThePrice() {
        #expect(HomeContent.Offer.allSeven.title(price: "£2.99") == "Get all seven, £2.99")
        #expect(HomeContent.Offer.otherSix.title(price: "$2.99") == "Get the other six, $2.99")
    }
}

struct RelativeDateTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    // Tuesday 22 December 2026, 3pm.
    private let now = date(2026, 12, 22, 15)

    private static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func played(_ date: Date) -> String {
        RelativeDate.lastPlayed(date, now: now, calendar: Self.calendar)
    }

    private func saved(_ date: Date) -> String {
        RelativeDate.saved(date, now: now, calendar: Self.calendar)
    }

    @Test func lastPlayedReadsLikeTheScreens() {
        #expect(played(Self.date(2026, 12, 22, 9)) == "Today")
        #expect(played(Self.date(2026, 12, 21, 23)) == "Yesterday")
        #expect(played(Self.date(2026, 12, 18)) == "This week")
        #expect(played(Self.date(2026, 12, 12)) == "Last week")
        #expect(played(Self.date(2026, 6, 15)) == "In June")
        #expect(played(Self.date(2025, 6, 15)) == "In June 2025")
    }

    @Test func savedGamesSayWhenTheyWerePutBy() {
        #expect(saved(now.addingTimeInterval(-60)) == "just now")
        #expect(saved(Self.date(2026, 12, 22, 9)) == "today")
        #expect(saved(Self.date(2026, 12, 21, 9)) == "yesterday")
        #expect(saved(Self.date(2026, 12, 19)) == "on Saturday")
        #expect(saved(Self.date(2026, 3, 3)) == "on 3 March")
    }
}
