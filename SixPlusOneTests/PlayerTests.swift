import Foundation
import SixPlusOneEngine
import SwiftData
import Testing
@testable import SixPlusOne

struct PlayerTests {
    @Test func addsPlayersInOrderAndTrimsNames() throws {
        let store = try TestLibrary()
        _ = try store.players("  Eva ", "Sam")
        #expect(store.library.players().map(\.name) == ["Eva", "Sam"])
    }

    @Test(arguments: ["Eva", "eva", " EVA "])
    func aTakenNameIsRefused(name: String) throws {
        let store = try TestLibrary()
        try store.library.addPlayer("Eva")
        #expect(throws: PlayerNameError.taken) { try store.library.addPlayer(name) }
        #expect(PlayerNameError.taken.localizedDescription == "Already a player")
    }

    @Test func namesHaveOneToTwelveCharacters() throws {
        let store = try TestLibrary()
        try store.library.addPlayer("Bartholomew!")
        #expect(throws: PlayerNameError.tooLong) { try store.library.addPlayer("Bartholomew!!") }
        #expect(throws: PlayerNameError.empty) { try store.library.addPlayer("   ") }
        #expect(PlayerNameError.tooLong.localizedDescription == "12 letters at most")
        #expect(PlayerNameError.empty.localizedDescription == "Enter a name")
    }

    @Test func deletingRemovesEverythingOfTheirs() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam", "Alex")
        let (eva, sam, alex) = (p[0], p[1], p[2])
        store.game(eva, sam, winner: eva)
        store.game(alex, sam, winner: alex)
        store.soloGame(.easy, winner: .near)
        store.library.saveGame(edition: 1, opponents: .pair(near: sam, far: eva), blackSeat: .near,
                               isTable: true, state: Data())
        store.library.saveGame(edition: 2, opponents: .pair(near: alex, far: sam), blackSeat: .near,
                               isTable: true, state: Data())

        store.library.deletePlayer(eva)

        #expect(store.library.players() == [sam, alex])
        #expect(store.library.rivalries().count == 1)
        #expect(store.library.history().count == 2)
        #expect(try store.library.context.fetchCount(.init(predicate: #Predicate<GameLogEntry> { _ in true })) == 2)
        #expect(try store.library.context.fetchCount(.init(predicate: #Predicate<SavedGame> { _ in true })) == 1)
        // The name is free again, and starts with a clean record.
        let again = try store.library.addPlayer("Eva")
        #expect(store.library.rivalry(again, sam).lastPlayed == nil)
    }
}

struct MergeTests {
    /// Eva was added on two devices, and each logged games before they met.
    private func twoDevices() throws -> (TestLibrary, sam: PlayerRef, first: PlayerRef, second: PlayerRef) {
        let store = try TestLibrary()
        let sam = try store.synced("Sam", addedAt: 1)
        let first = try store.synced("Eva", addedAt: 2)
        let second = try store.synced("eva", addedAt: 3)
        store.game(first, sam, winner: first)
        store.game(sam, second, winner: second)
        store.game(second, sam, winner: sam)
        return (store, sam, first, second)
    }

    @Test func playersWithOneNameAreOnePerson() throws {
        let (store, sam, first, _) = try twoDevices()
        #expect(store.library.players() == [sam, first])
        let record = store.library.rivalry(first, sam)
        #expect((record.firstWins, record.secondWins, record.draws) == (2, 1, 0))
        #expect(store.library.rivalries().count == 1)
        #expect(store.library.history().count == 3)
    }

    @Test func aGameThatArrivesTwiceCountsOnce() throws {
        let (store, sam, first, _) = try twoDevices()
        let original = try #require(store.library.history().first)
        let copy = GameLogEntry(id: original.id, edition: original.edition, date: original.date)
        copy.blackPlayerID = first.id
        copy.whitePlayerID = sam.id
        copy.winner = "black"
        store.library.context.insert(copy)
        #expect(store.library.history().count == 3)
        #expect(store.library.rivalry(first, sam).firstWins == 2)
    }

    @Test func savedGamesMergeAndTheLatestWins() throws {
        let (store, sam, first, second) = try twoDevices()
        for (player, byte, seconds) in [(first, UInt8(1), 10.0), (second, UInt8(2), 20.0)] {
            let row = SavedGame(edition: 1, savedAt: Date(timeIntervalSince1970: seconds))
            row.nearPlayerID = player.id
            row.farPlayerID = sam.id
            row.state = Data([byte])
            store.library.context.insert(row)
        }
        let saved = store.library.savedGame(edition: 1, opponents: .pair(near: first, far: sam))
        #expect(saved?.state == Data([2]))
        #expect(saved?.opponents == .pair(near: first, far: sam))
        store.library.discardSavedGame(edition: 1, opponents: .pair(near: sam, far: first))
        #expect(store.library.savedGame(edition: 1, opponents: .pair(near: first, far: sam)) == nil)
    }

    @Test func deletingAMergedPlayerRemovesEveryCopy() throws {
        let (store, sam, first, _) = try twoDevices()
        store.library.deletePlayer(first)
        #expect(store.library.players() == [sam])
        #expect(store.library.history().isEmpty)
    }

    @Test func anEarlierDuplicateArrivingMidGameKeepsTheRecord() throws {
        let store = try TestLibrary()
        let sam = try store.synced("Sam", addedAt: 1)
        let eva = try store.synced("Eva", addedAt: 5)
        store.game(eva, sam, winner: eva)
        store.library.saveGame(edition: 1, opponents: .pair(near: eva, far: sam), blackSeat: .near,
                               isTable: true, state: Data([1]))
        // Eva's other device syncs, and its earlier entry now stands for them.
        try store.synced("Eva", addedAt: 2)

        #expect(store.library.rivalry(eva, sam).firstWins == 1)
        let held = Opponents.pair(near: eva, far: sam)
        #expect(store.library.blackSeat(edition: 1, opponents: held, firstMove: .takeTurns) == .far)
        #expect(store.library.savedGame(edition: 1, opponents: held)?.state == Data([1]))
        store.library.discardSavedGame(edition: 1, opponents: held)
        #expect(store.library.savedGame(edition: 1, opponents: held) == nil)
    }

    @Test func aGameWaitsForItsPlayerToArrive() throws {
        let store = try TestLibrary()
        let sam = try store.synced("Sam", addedAt: 1)
        let eva = PlayerRef(id: UUID(), name: "Eva")
        store.game(sam, eva, winner: eva)
        #expect(store.library.history().isEmpty)
        try store.synced("Eva", addedAt: 2, id: eva.id)
        #expect(store.library.rivalry(eva, sam).firstWins == 1)
    }
}
