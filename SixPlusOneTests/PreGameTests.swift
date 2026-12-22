import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct PreGameTests {
    let store: TestLibrary
    let edition = EditionInfo.all(region: nil)[5]

    init() throws { store = try TestLibrary() }

    private func model(owned: Bool = true) -> PreGameModel {
        PreGameModel(edition: edition, isOwned: owned, library: store.library)
    }

    // MARK: - The first time

    @Test func beforeAnyoneHasPlayedTwoNamesAreTyped() throws {
        let model = model()
        #expect(model.isFirstTime && model.selection == .typed && !model.isSolo)
        model.firstName = "Alex"
        model.secondName = " Sam "
        let opponents = try model.opponents()
        #expect(opponents.name(.near) == "Alex" && opponents.name(.far) == "Sam")
        #expect(store.library.players().map(\.name) == ["Alex", "Sam"])
    }

    @Test func aTypedNameThatIsAlreadyAPlayerIsThatPlayer() throws {
        let alex = try store.library.addPlayer("Alex")
        let model = model()
        model.firstName = "ALEX"
        model.secondName = "Sam"
        guard case .pair(let near, _) = try model.opponents() else { Issue.record("not a pair"); return }
        #expect(near == alex)
        #expect(store.library.players().count == 2)
    }

    @Test func typedNamesAreCheckedBeforeAnyoneIsAdded() throws {
        let model = model()
        #expect(throws: PlayerNameError.empty) { try model.opponents() }
        model.firstName = "Alex"
        #expect(throws: PlayerNameError.empty) { try model.opponents() }
        model.secondName = "alex"
        #expect(throws: PlayerNameError.same) { try model.opponents() }
        model.secondName = "Bartholomew!!"
        #expect(throws: PlayerNameError.tooLong) { try model.opponents() }
        #expect(store.library.players().isEmpty, "a refused start adds nobody")
    }

    @Test func playingTheComputerNeedsNoNames() throws {
        let model = model()
        model.selection = .solo
        model.level = .hard
        #expect(try model.opponents() == .solo(.hard))
    }

    // MARK: - Recent pairings

    @Test func recentPairingsComeMostRecentFirstAndTheLatestIsChosen() throws {
        let p = try store.players("Alex", "Sam", "Eva", "Chris", "Priya", "Tom", "Jo", "Grace")
        store.game(p[0], p[1], winner: p[0])
        store.game(p[2], p[3], winner: p[2])
        store.game(p[4], p[5], winner: p[5])
        store.game(p[6], p[7], winner: p[6])
        let model = model()
        #expect(!model.isFirstTime)
        #expect(model.pairs.count == 3)
        #expect(model.pairs.map(\.title) == ["Grace v Jo", "Priya v Tom", "Chris v Eva"])
        #expect(model.selectedPair == model.pairs.first)
    }

    @Test func eachPairingShowsItsRecord() throws {
        let p = try store.players("Alex", "Sam")
        for _ in 0..<2 { store.game(p[0], p[1], winner: p[0]) }
        store.game(p[0], p[1], winner: p[1])
        store.game(p[0], p[1], winner: nil)
        #expect(model().pairs.first?.record == "2–1")
    }

    @Test func playersChosenByNameGoToTheTopAndAreSelected() throws {
        let p = try store.players("Alex", "Sam", "Eva", "Tom")
        store.game(p[0], p[1], winner: p[0])
        store.game(p[2], p[3], winner: p[2])
        let model = model()
        model.selection = .solo
        model.choose(near: p[1], far: p[0])
        #expect(model.pairs.first?.title == "Sam v Alex")
        #expect(model.selection == .pair(model.pairs[0].id))
        #expect(model.pairs.first?.record == "0–1")

        // Choosing a pair already on the list does not repeat it.
        model.choose(near: p[3], far: p[2])
        #expect(model.pairs.count == 2)
        #expect(model.pairs.first?.near == p[3])
    }

    @Test func playersWhoHaveNotPlayedHaveNoRecordYet() throws {
        let p = try store.players("Alex", "Sam", "Eva")
        store.game(p[0], p[1], winner: p[0])
        let model = model()
        model.choose(near: p[2], far: p[0])
        #expect(model.pairs.first?.record == nil)
    }

    @Test func theListHoldsThreeRecentPairingsAndOneChosenByHand() throws {
        let p = try store.players("A1", "B1", "C1", "D1", "E1", "F1", "G1", "H1")
        store.game(p[0], p[1], winner: p[0])
        store.game(p[2], p[3], winner: p[2])
        store.game(p[4], p[5], winner: p[4])
        let model = model()
        model.choose(near: p[6], far: p[7])
        #expect(model.pairs.count == 4)
        model.choose(near: p[0], far: p[6])
        #expect(model.pairs.count == 4)
    }

    // MARK: - Starting

    @Test func aPairingStartsAGameInTheirSeats() throws {
        let p = try store.players("Alex", "Sam")
        store.game(p[0], p[1], winner: p[0])
        let model = model()
        model.isTable = false
        let opponents = try model.opponents()
        let request = model.request(opponents)
        #expect(opponents == .pair(near: p[0], far: p[1]))
        #expect(!request.isTable && request.resume == nil)
    }

    @Test func soloHasNoTableMode() {
        let model = model()
        model.selection = .solo
        model.isTable = true
        let request = model.request(.solo(.easy))
        #expect(!request.isTable)
    }

    @Test func aGameInAnEditionNotOwnedIsAFreeTry() {
        #expect(model(owned: false).request(.solo(.easy)).isFreeTry)
        #expect(!model(owned: true).request(.solo(.easy)).isFreeTry)
    }

    @Test func aSavedGameIsOnlyOfferedForOwnedEditions() throws {
        let p = try store.players("Alex", "Sam")
        let opponents = Opponents.pair(near: p[0], far: p[1])
        store.library.saveGame(edition: edition.number, opponents: opponents, blackSeat: .near,
                               isTable: true, state: Data([1]))
        #expect(model(owned: true).savedGame(for: opponents)?.edition == edition.number)
        #expect(model(owned: false).savedGame(for: opponents) == nil)
        #expect(model(owned: true).savedGame(for: .solo(.easy)) == nil)
    }

    @Test func theSoloLineGivesTheRecordAtThatLevel() {
        let model = model()
        #expect(model.soloSummary(.hard) == "Hard: no games yet")
        for _ in 0..<7 { store.soloGame(.medium, winner: .near) }
        for _ in 0..<4 { store.soloGame(.medium, winner: .far) }
        #expect(model.soloSummary(.medium) == "Medium: 7 won, 4 lost")
        store.soloGame(.medium, winner: nil)
        #expect(model.soloSummary(.medium) == "Medium: 7 won, 4 lost, 1 drawn")
        #expect(model.soloSummary(.easy) == "Easy: no games yet")
    }

    @Test func theLevelStartsAtMedium() {
        #expect(model().level == .medium)
        #expect(model().isTable)
    }
}
