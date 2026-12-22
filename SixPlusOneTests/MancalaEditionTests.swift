import CoreGraphics
import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct MancalaEditionTests {
    let edition = MancalaEdition()
    typealias Rules = Mancala

    private func position(_ counts: [Int], toMove: Side = .black) -> Rules.State {
        Rules.State(counts: counts, toMove: toMove)
    }

    // MARK: - Words

    @Test func itIsNumberThreeInBrass() {
        #expect(edition.info.title == "No.3 Mancala")
        #expect(edition.info.material == .brass)
        #expect(Catalogue.playable(3)?.info == edition.info)
        #expect(edition.playersSitAtLongSides)
    }

    @Test func theSideToMoveIsToldItIsTheirMove() {
        let start = edition.rules.initialState()
        #expect(edition.status(for: .black, in: start) == "Your move.")
        #expect(edition.status(for: .white, in: start) == nil)
    }

    @Test func aLastSeedInTheStoreSaysGoAgain() {
        let state = edition.rules.applying(2, to: edition.rules.initialState())
        #expect(edition.status(for: .black, in: state) == "Last seed in your store. Go again.")
        #expect(edition.status(for: .white, in: state) == nil)
    }

    @Test func aCaptureIsReportedToWhoeverMadeIt() {
        let counts = [1, 0, 2, 0, 0, 1, 0, 3, 3, 3, 3, 5, 3, 0]
        let state = edition.rules.applying(0, to: position(counts))
        // Six seeds went to black's store, and it is white's turn.
        #expect(edition.status(for: .black, in: state) == "Capture. 6 seeds to your store.")
        #expect(edition.status(for: .white, in: state) == nil)
        // Once white has moved, it is plain again.
        let after = edition.rules.applying(0, to: state)
        #expect(edition.status(for: .black, in: after) == "Your move.")
    }

    @Test func theWinnerHasTheMostSeeds() {
        let counts = [0, 0, 0, 0, 0, 1, 25, 3, 0, 0, 0, 0, 0, 19]
        let state = edition.rules.applying(5, to: position(counts))
        #expect(edition.status(for: .black, in: state) == "Most seeds.")
        #expect(edition.status(for: .white, in: state) == nil)
    }

    @Test func aDrawSaysWhy() {
        #expect(edition.drawReason(in: edition.rules.initialState()) == "24 seeds each.")
    }

    // MARK: - The board's shape

    @Test func theBoardIsThreeTimesAsLongAsItIsWideAndFitsTheSpace() {
        for space in [CGSize(width: 335, height: 450), CGSize(width: 200, height: 900), CGSize(width: 300, height: 300)] {
            let geometry = MancalaGeometry(fitting: space)
            #expect(geometry.width <= space.width + 0.001)
            #expect(geometry.height <= space.height + 0.001)
            #expect(abs(geometry.height / geometry.width - MancalaGeometry.ratio) < 0.001)
        }
        #expect(edition.boardRatio == MancalaGeometry.ratio)
    }

    @Test func everyPitAndStoreSitsInsideTheBoardWithoutTouchingAnother() {
        let geometry = MancalaGeometry(fitting: CGSize(width: 320, height: 1000))
        let board = CGRect(origin: .zero, size: geometry.size)
        var rects: [CGRect] = []
        for isNear in [true, false] {
            for pit in 0..<6 {
                let center = geometry.pitCenter(isNear: isNear, pit: pit)
                let d = geometry.pitDiameter
                rects.append(CGRect(x: center.x - d / 2, y: center.y - d / 2, width: d, height: d))
            }
            let store = geometry.storeCenter(isNear: isNear)
            rects.append(CGRect(x: store.x - geometry.storeSize.width / 2, y: store.y - geometry.storeSize.height / 2,
                                width: geometry.storeSize.width, height: geometry.storeSize.height))
        }
        for rect in rects { #expect(board.contains(rect)) }
        for (i, a) in rects.enumerated() {
            for b in rects[(i + 1)...] { #expect(!a.intersects(b)) }
        }
    }

    @Test func theNearPlayersPitsRunUpTheRightAndTheFarPlayersDownTheLeft() {
        let geometry = MancalaGeometry(fitting: CGSize(width: 320, height: 1000))
        let near = (0..<6).map { geometry.pitCenter(isNear: true, pit: $0) }
        let far = (0..<6).map { geometry.pitCenter(isNear: false, pit: $0) }
        #expect(zip(near, near.dropFirst()).allSatisfy { $0.y > $1.y })
        #expect(zip(far, far.dropFirst()).allSatisfy { $0.y < $1.y })
        #expect(near.allSatisfy { $0.x > geometry.width / 2 })
        #expect(far.allSatisfy { $0.x < geometry.width / 2 })
        // Each store follows the last pit, and the pit across from pit 0 is the other's pit 5.
        #expect(geometry.storeCenter(isNear: true).y < near[5].y)
        #expect(geometry.storeCenter(isNear: false).y > far[5].y)
        #expect(near[0].y == far[5].y)
    }

    @Test func aTapInAPitsCellPicksThatPit() {
        let geometry = MancalaGeometry(fitting: CGSize(width: 320, height: 1000))
        for isNear in [true, false] {
            for pit in 0..<6 {
                let cell = geometry.pitCell(isNear: isNear, pit: pit)
                for point in [CGPoint(x: cell.midX, y: cell.midY), CGPoint(x: cell.minX + 4, y: cell.minY + 4),
                              CGPoint(x: cell.maxX - 4, y: cell.maxY - 4)] {
                    let hit = geometry.pit(at: point)
                    #expect(hit?.isNear == isNear && hit?.pit == pit)
                }
            }
        }
        #expect(geometry.pit(at: CGPoint(x: 100, y: 5)) == nil)
        #expect(geometry.pit(at: CGPoint(x: 100, y: geometry.height - 5)) == nil)
    }

    @Test func seedsStayInsideTheirPitAtEveryCount() {
        let geometry = MancalaGeometry(fitting: CGSize(width: 320, height: 1000))
        for count in 1...48 {
            let layout = geometry.pitSeeds(count)
            #expect(layout.offsets.count == count)
            for offset in layout.offsets {
                let reach = (offset.width * offset.width + offset.height * offset.height).squareRoot() + layout.diameter / 2
                #expect(reach <= geometry.pitDiameter / 2)
            }
        }
    }

    @Test func seedsInAPitDoNotMoveAsMoreArrive() {
        let geometry = MancalaGeometry(fitting: CGSize(width: 320, height: 1000))
        let three = geometry.pitSeeds(3)
        let four = geometry.pitSeeds(4)
        #expect(three.diameter == four.diameter)
        #expect(Array(four.offsets.prefix(3)) == three.offsets)
    }

    @Test func seedsStayInsideTheirStoreAtEveryCount() {
        let geometry = MancalaGeometry(fitting: CGSize(width: 320, height: 1000))
        for isNear in [true, false] {
            let center = geometry.storeCenter(isNear: isNear)
            let area = CGRect(x: center.x - geometry.storeSize.width / 2, y: center.y - geometry.storeSize.height / 2,
                              width: geometry.storeSize.width, height: geometry.storeSize.height)
            for count in 1...48 {
                let layout = geometry.storeSeeds(count, isNear: isNear)
                #expect(layout.points.count == count)
                for point in layout.points {
                    #expect(area.insetBy(dx: layout.diameter / 2, dy: layout.diameter / 2).contains(point))
                }
            }
        }
    }

    // MARK: - Played out seed by seed

    @Test func aMoveIsPlayedOutOneSeedAtATimeAndEndsWhereTheGameIs() async throws {
        let rules = edition.rules
        let start = rules.initialState()
        let show = SowingShow(start)
        let next = rules.applying(0, to: start)
        show.follow(next, by: 0, rules: rules)
        #expect(show.isBusy)
        for _ in 0..<100 where show.isBusy { try await Task.sleep(for: .milliseconds(50)) }
        #expect(!show.isBusy)
        #expect(show.counts == next.counts)
        #expect(show.landing == 4)
        #expect(show.path == [1, 2, 3, 4])
    }

    @Test func aPositionThatIsNotTheResultOfTheMoveIsShownAtOnce() {
        let rules = edition.rules
        let start = rules.initialState()
        let show = SowingShow(start)
        let elsewhere = rules.applying(1, to: start)
        // Undo and rematch change the position without a move that leads to it.
        show.follow(elsewhere, by: 0, rules: rules)
        #expect(!show.isBusy)
        #expect(show.counts == elsewhere.counts)
        show.follow(start, by: nil, rules: rules)
        #expect(show.counts == start.counts)
        #expect(show.landing == nil)
    }

    // MARK: - Played in a session

    private func session(_ opponents: Opponents, store: TestLibrary) -> GameSession<Mancala> {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "MancalaEditionTests")!)
        settings.firstMove = .takeTurns
        let session = GameSession(
            edition: 3, rules: Mancala(hardTime: .milliseconds(50)),
            request: LaunchRequest(opponents: opponents, isTable: false),
            library: store.library, settings: settings)
        session.begin()
        return session
    }

    @Test func aLastSeedInYourStoreKeepsTheTurn() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        let first = game.seatToMove
        game.play(2)
        #expect(game.seatToMove == first)
        game.play(0)
        #expect(game.seatToMove == first.other)
    }

    @Test func anEmptyPitCannotBePlayed() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        game.play(0)
        game.play(0)
        // The first player's pit 0 is empty now, and it is their turn again.
        let before = game.state
        game.play(0)
        #expect(game.state == before)
    }

    @Test func undoTakesBackAMove() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        let start = game.state
        let first = game.seatToMove
        game.play(0)
        #expect(game.canUndo(first))
        game.undo()
        #expect(game.state == start)
    }

    @Test func aWholeGameEndsAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        while game.end == nil { game.play(game.rules.legalMoves(in: game.state)[0]) }
        #expect(game.state.store(of: .black) + game.state.store(of: .white) == Rules.seedCount)
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins + rivalry.draws == 1)
    }

    @Test(arguments: Level.allCases)
    func theComputerAnswersWithALegalMove(level: Level) async throws {
        let store = try TestLibrary()
        let game = session(.solo(level), store: store)
        if game.isComputerTurn { await game.thinking?.value }
        let before = game.state
        game.play(game.rules.legalMoves(in: game.state)[0])
        let afterYou = game.state
        if game.isComputerTurn { await game.thinking?.value }
        #expect(game.state != afterYou || !game.isComputerTurn)
        #expect(game.state != before)
        #expect(game.state.counts.reduce(0, +) == Rules.seedCount)
    }

    @Test func aSavedGameCarriesOnFromWhereItWas() throws {
        let state = edition.rules.applying(2, to: edition.rules.initialState())
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(Rules.State.self, from: data)
        #expect(decoded == state)
        #expect(decoded.note == .goAgain)
        #expect(edition.status(for: .black, in: decoded) == "Last seed in your store. Go again.")
    }
}
