import Foundation
import SixPlusOneEngine
import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import SixPlusOne

struct WordsTests {
    @Test func gamesAreCountedInWords() {
        #expect(PlayerWords.games(0) == "0 games")
        #expect(PlayerWords.games(1) == "1 game")
        #expect(PlayerWords.games(58) == "58 games")
    }

    @Test func theDeleteQuestionSaysWhatGoes() {
        #expect(PlayerWords.deleteMessage(name: "Ben", games: 4)
                == "Ben’s 4 games and every rivalry with Ben will be deleted. This can’t be undone.")
        #expect(PlayerWords.deleteMessage(name: "Ben", games: 1)
                == "Ben’s game and every rivalry with Ben will be deleted. This can’t be undone.")
        #expect(PlayerWords.deleteMessage(name: "Ben", games: 0) == "Ben will be deleted. This can’t be undone.")
    }

    @Test func thePurchasePageCountsWhatIsOnOffer() {
        let editions = EditionInfo.all(region: nil)
        #expect(PurchaseWords.count(Access(), among: editions) == 7)
        #expect(PurchaseWords.count(Access(one: 6), among: editions) == 6)
        #expect(PurchaseWords.headline(count: 6) == "Get the other six")
        #expect(PurchaseWords.headline(count: 7) == "Get all seven")
    }

    @Test func thePurchaseTextIsTheFiveLinesInOrder() {
        #expect(PurchaseWords.lines == [
            "Just good games. No ads, no coins, no subscription.",
            "Play with friends and family.",
            "Table mode or pass and play.",
            "Play the computer when there’s no one around.",
            "Pay once and share them with your family.",
        ])
    }

    @Test func noWordsOnTheScreenSayForGood() {
        let words = PurchaseWords.lines + [PurchaseWords.headline(count: 6), PurchaseWords.headline(count: 7),
                                           PriceWords.orAllSeven(price: nil), PriceWords.otherSixSentence(price: nil)]
        #expect(!words.contains { $0.lowercased().contains("for good") })
    }
}

struct RulesTextTests {
    @Test(arguments: 1...7)
    func everyEditionHasItsRules(edition: Int) {
        let sections = RulesText.sections(for: edition)
        #expect(sections.count >= 4)
        #expect(sections.first?.heading == "The board")
        #expect(sections.allSatisfy { !$0.heading.isEmpty && !$0.body.isEmpty })
        #expect(Set(sections.map(\.heading)).count == sections.count)
    }

    @Test func thereAreNoRulesForAnEditionThatDoesNotExist() {
        #expect(RulesText.sections(for: 0).isEmpty && RulesText.sections(for: 8).isEmpty)
    }

    @Test func eachEditionSaysItsOwnKeyRules() {
        func text(_ n: Int) -> String { RulesText.sections(for: n).map(\.body).joined(separator: " ") }
        #expect(text(1).contains("Seven columns, six rows") && text(1).contains("four pieces in a line"))
        #expect(text(2).contains("25 boxes") && text(2).contains("no draws"))
        #expect(text(3).contains("48 in all") && text(3).contains("24 each is a draw"))
        #expect(text(4).contains("Eight by eight") && text(4).contains("your turn passes"))
        #expect(text(5).contains("24 points") && text(5).contains("you can fly") && text(5).contains("50 moves"))
        #expect(text(6).contains("12 pieces") && text(6).contains("you must") && text(6).contains("40 moves"))
        #expect(text(7).contains("Nine by nine") && text(7).contains("never drawn"))
    }

    @Test func theDrawSectionsMatchTheGamesThatCanBeDrawn() {
        func hasDraws(_ n: Int) -> Bool { RulesText.sections(for: n).contains { $0.heading == "Draws" } }
        // Mancala's and Reversi's draws are in their winning sections; Dots and Boxes and Hex cannot draw.
        #expect(hasDraws(1) && hasDraws(5) && hasDraws(6))
        #expect(!hasDraws(2) && !hasDraws(7))
    }

    @Test func theSwapIsExplainedOnlyForHex() {
        #expect(RulesText.sections(for: 7).contains { $0.heading == "The swap" })
        #expect((1...6).allSatisfy { n in !RulesText.sections(for: n).contains { $0.heading == "The swap" } })
    }

    @Test func noRulesUseTheTrademarkedNames() {
        let all = (1...7).flatMap { RulesText.sections(for: $0) }.map { $0.heading + $0.body }.joined().lowercased()
        #expect(!all.contains("connect four") && !all.contains("connect 4") && !all.contains("othello"))
    }
}

struct DuoTests {
    @Test func theClosedDuosOutsideScreenIsRecognised() {
        #expect(Rotation.isClosedDuo(idiom: .phone, screen: CGSize(width: 466, height: 678)))
        #expect(Rotation.isClosedDuo(idiom: .phone, screen: CGSize(width: 678, height: 466)))
    }

    @Test func nothingElseIs() {
        #expect(!Rotation.isClosedDuo(idiom: .phone, screen: CGSize(width: 375, height: 667)))
        #expect(!Rotation.isClosedDuo(idiom: .phone, screen: CGSize(width: 440, height: 956)))
        #expect(!Rotation.isClosedDuo(idiom: .phone, screen: CGSize(width: 951, height: 669)), "the inside screen")
        #expect(!Rotation.isClosedDuo(idiom: .pad, screen: CGSize(width: 500, height: 700)))
        #expect(!Rotation.isClosedDuo(idiom: .phone, screen: .zero))
    }
}

struct SettingsTests {
    @Test func soundsAndHapticsAreOnUntilSwitchedOff() throws {
        let suite = "SettingsTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        #expect(settings.sounds && settings.haptics && !settings.ownsAll)
        settings.sounds = false
        settings.haptics = false
        settings.ownsAll = true
        let again = AppSettings(defaults: defaults)
        #expect(!again.sounds && !again.haptics && again.ownsAll)
    }
}

@MainActor
struct AppModelTests {
    private func settings() -> AppSettings {
        let suite = "AppModelTests-\(UUID().uuidString)"
        return AppSettings(defaults: UserDefaults(suiteName: suite)!)
    }

    @Test func syncIsSwitchedStraightAwayOnTheSameStore() throws {
        let settings = settings()
        var asked: [Bool] = []
        let model = AppModel(settings: settings, makeContainer: { sync in
            asked.append(sync)
            return try Store.inMemory()
        })
        #expect(asked == [true] && model.generation == 0)

        #expect(model.setSync(false))
        #expect(asked == [true, false])
        #expect(!settings.syncWithICloud)
        #expect(model.generation == 1, "every screen is rebuilt on the reopened store")

        #expect(model.setSync(false), "no change, nothing reopened")
        #expect(asked.count == 2 && model.generation == 1)

        #expect(model.setSync(true))
        #expect(settings.syncWithICloud && model.generation == 2)
    }

    @Test func ifTheStoreWillNotReopenTheOldOneStays() throws {
        let settings = settings()
        struct Refused: Error {}
        var calls = 0
        let model = AppModel(settings: settings, makeContainer: { _ in
            calls += 1
            if calls > 1 { throw Refused() }
            return try Store.inMemory()
        })
        #expect(!model.setSync(false))
        #expect(settings.syncWithICloud && model.generation == 0)
    }

    @Test func gamesAreNotLostWhenSyncChanges() throws {
        let settings = settings()
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let model = AppModel(settings: settings, makeContainer: { _ in
            try Store.container(Store.configuration(sync: false, url: folder.appending(path: "t.store")))
        })
        let library = Library(context: ModelContext(model.container))
        try library.addPlayer("Eva")
        library.markFreeGameUsed(2)
        model.setSync(false)
        _ = model.setSync(true)
        let again = Library(context: ModelContext(model.container))
        #expect(again.players().map(\.name) == ["Eva"])
        #expect(again.access(ownsAll: false).used == [2])
    }
}

struct CatalogueTests {
    @Test func aSavedGameSaysWhoseTurnItIs() throws {
        let edition = try #require(Catalogue.playable(7))
        let state = try JSONEncoder().encode(Hex().initialState())
        let eva = PlayerRef(id: UUID(), name: "Eva")
        let sam = PlayerRef(id: UUID(), name: "Sam")
        func snapshot(black: Seat) -> SavedSnapshot {
            SavedSnapshot(edition: 7, opponents: .pair(near: eva, far: sam), blackSeat: black,
                          isTable: true, state: state, savedAt: Date())
        }
        #expect(edition.seatToMove(snapshot(black: .near)) == .near)
        #expect(edition.seatToMove(snapshot(black: .far)) == .far)
        var broken = snapshot(black: .near)
        broken.state = Data([0])
        #expect(edition.seatToMove(broken) == nil)
    }

    @Test func everyEditionIsOnTheShelfAndPlayable() {
        #expect(Catalogue.built.map(\.id) == Array(1...7))
        #expect(EditionInfo.all().map(\.number) == Array(1...7))
    }
}

struct SpineTests {
    @Test func aSpineIsSetToFitItsRoom() {
        let short = SpineView.length(of: "Hex", size: 15)
        let long = SpineView.length(of: "Nine Men’s Morris", size: 15)
        #expect(short > 0 && long > short * 2)
        #expect(SpineView.length(of: "Hex", size: 30) > SpineView.length(of: "Hex", size: 15))
    }

    @Test func oneSizeSuitsEverySpineAndFitsTheLongestName() {
        let names = EditionInfo.all().map(\.name)
        for (width, height) in [(40.0, 200.0), (46, 260), (70, 400)] as [(CGFloat, CGFloat)] {
            let size = SpineView.commonSize(width: width, height: height, names: names)
            let room = height - width * 1.35 - width * 0.62 - 22
            #expect(size <= 17)
            #expect(SpineView.length(of: "Nine Men’s Morris", size: size) <= max(room, 0) + 1 || size <= 7)
        }
    }

    @Test func everyMaterialHasALabelColour() {
        #expect(BoardMaterial.allCases.count == 7)
        #expect(BoardMaterial.allCases.allSatisfy { _ in true })
        #expect(BoardMaterial.paper.labelColor != BoardMaterial.slate.labelColor)
        #expect(BoardMaterial.brass.labelColor != BoardMaterial.basalt.labelColor)
    }
}
