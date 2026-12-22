import Foundation
import SixPlusOneEngine
import SwiftData
import Testing
@testable import SixPlusOne

struct RecordTests {
    @Test func countsWinsAndDrawsWhicheverSeatAndColour() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam")
        let (eva, sam) = (p[0], p[1])
        store.game(eva, sam, winner: eva, black: .near)
        store.game(sam, eva, winner: eva, black: .near)
        store.game(eva, sam, winner: eva, black: .far)
        store.game(sam, eva, winner: sam, black: .far)
        store.game(eva, sam, winner: nil, edition: 6)

        let record = store.library.rivalry(eva, sam)
        #expect((record.firstWins, record.secondWins, record.draws) == (3, 1, 1))
        #expect(record.summary == "3–1, 1 drawn")
        #expect(record.lastPlayed == store.library.history().last?.date)
        #expect(store.library.rivalry(sam, eva).summary == "1–3, 1 drawn")
        #expect(Records.summary(14, 11, draws: 0) == "14–11")
    }

    @Test func aStreakEndsWithADrawOrALoss() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam")
        let (eva, sam) = (p[0], p[1])
        func streak() -> Rivalry.Streak? { store.library.rivalry(eva, sam).streak }

        #expect(streak() == nil)
        for _ in 0..<5 { store.game(eva, sam, winner: eva) }
        #expect(streak() == Rivalry.Streak(winner: eva, count: 5))
        store.game(sam, eva, winner: sam)
        #expect(streak() == Rivalry.Streak(winner: sam, count: 1))
        store.game(sam, eva, winner: nil)
        #expect(streak() == nil)
        store.game(sam, eva, winner: sam)
        #expect(streak() == Rivalry.Streak(winner: sam, count: 1))
    }

    @Test func rivalriesListMostRecentFirst() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam", "Alex")
        let (eva, sam, alex) = (p[0], p[1], p[2])
        store.game(eva, sam, winner: eva)
        store.game(sam, alex, winner: nil)
        store.game(alex, eva, winner: alex)
        store.game(sam, eva, winner: sam)

        let list = store.library.rivalries()
        #expect(list.map { [$0.first.name, $0.second.name] } == [["Eva", "Sam"], ["Alex", "Eva"], ["Alex", "Sam"]])
        #expect(list[0].summary == "1–1")
    }

    @Test func soloRecordsAreKeptByLevel() throws {
        let store = try TestLibrary()
        store.soloGame(.easy, winner: .near, black: .near)
        store.soloGame(.easy, winner: .near, black: .far, edition: 3)
        store.soloGame(.easy, winner: .far, black: .far)
        store.soloGame(.easy, winner: nil)
        store.soloGame(.hard, winner: .far)

        #expect(store.library.soloRecord(.easy).summary == "2–1, 1 drawn")
        #expect(store.library.soloRecord(.hard).summary == "0–1")
        #expect(store.library.soloRecord(.medium) == SoloRecord())
        #expect(store.library.rivalries().isEmpty)
    }

    @Test func theLogKeepsWhatHappened() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam")
        store.library.record(edition: 4, opponents: .pair(near: p[0], far: p[1]), blackSeat: .far,
                             winner: .near, resigned: true)
        let game = try #require(store.library.history().first)
        #expect(game.edition == 4)
        #expect(game.contest == .pair(black: p[1], white: p[0]))
        #expect(game.winner == .white)
        #expect(game.resigned)
    }
}

struct FirstMoveTests {
    @Test func takeTurnsAlternatesByEditionAndRivalry() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam", "Alex")
        let (eva, sam, alex) = (p[0], p[1], p[2])
        func black(_ near: PlayerRef, _ far: PlayerRef, edition: Int = 1) -> Seat {
            store.library.blackSeat(edition: edition, opponents: .pair(near: near, far: far), firstMove: .takeTurns)
        }
        #expect(black(eva, sam) == .near)
        store.game(eva, sam, winner: eva, black: .near)
        #expect(black(eva, sam) == .far)
        // Changing seats does not change whose turn it is to start.
        #expect(black(sam, eva) == .near)
        #expect(black(eva, sam, edition: 2) == .near)
        #expect(black(eva, alex) == .near)
        store.game(eva, sam, winner: eva, black: .far)
        #expect(black(eva, sam) == .near)
    }

    @Test func takeTurnsAlternatesByLevelInSolo() throws {
        let store = try TestLibrary()
        func black(_ level: Level) -> Seat {
            store.library.blackSeat(edition: 1, opponents: .solo(level), firstMove: .takeTurns)
        }
        #expect(black(.easy) == .near)
        store.soloGame(.easy, winner: nil, black: .near)
        #expect(black(.easy) == .far)
        #expect(black(.hard) == .near)
        store.soloGame(.easy, winner: nil, black: .far)
        #expect(black(.easy) == .near)
    }

    @Test func randomFollowsTheCoin() throws {
        let store = try TestLibrary()
        for (heads, seat) in [(true, Seat.near), (false, Seat.far)] {
            #expect(store.library.blackSeat(edition: 1, opponents: .solo(.easy), firstMove: .random,
                                            coin: { heads }) == seat)
        }
    }
}

struct SavedGameTests {
    @Test func savingAgainReplacesItWhicheverSeatIsWhich() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam")
        let (eva, sam) = (p[0], p[1])
        store.library.saveGame(edition: 1, opponents: .pair(near: eva, far: sam), blackSeat: .near,
                               isTable: true, state: Data([1]))
        store.library.saveGame(edition: 1, opponents: .pair(near: sam, far: eva), blackSeat: .far,
                               isTable: false, state: Data([2]))

        let saved = try #require(store.library.savedGame(edition: 1, opponents: .pair(near: eva, far: sam)))
        #expect(saved.state == Data([2]))
        #expect(saved.opponents == .pair(near: sam, far: eva))
        #expect(saved.blackSeat == .far)
        #expect(!saved.isTable)
        #expect(try store.library.context.fetchCount(.init(predicate: #Predicate<SavedGame> { _ in true })) == 1)
        // A saved game is not a finished one.
        #expect(store.library.history().isEmpty)
    }

    @Test func oneForEachEditionRivalryAndLevel() throws {
        let store = try TestLibrary()
        let p = try store.players("Eva", "Sam")
        let pair = Opponents.pair(near: p[0], far: p[1])
        for (edition, opponents, byte) in [(1, pair, 1), (2, pair, 2), (1, .solo(.easy), 3), (1, .solo(.hard), 4)] {
            store.library.saveGame(edition: edition, opponents: opponents, blackSeat: .near,
                                   isTable: false, state: Data([UInt8(byte)]))
        }
        #expect(store.library.savedGame(edition: 1, opponents: pair)?.state == Data([1]))
        #expect(store.library.savedGame(edition: 2, opponents: pair)?.state == Data([2]))
        #expect(store.library.savedGame(edition: 1, opponents: .solo(.easy))?.state == Data([3]))
        #expect(store.library.savedGame(edition: 1, opponents: .solo(.hard))?.opponents == .solo(.hard))
        #expect(store.library.savedGame(edition: 1, opponents: .solo(.medium)) == nil)

        store.library.discardSavedGame(edition: 1, opponents: pair)
        #expect(store.library.savedGame(edition: 1, opponents: pair) == nil)
        #expect(store.library.savedGame(edition: 2, opponents: pair) != nil)
    }
}
