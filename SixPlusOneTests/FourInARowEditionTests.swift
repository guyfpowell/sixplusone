import CoreGraphics
import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct FourInARowEditionTests {
    let edition = FourInARowEdition()

    private func play(_ columns: [Int]) -> FourInARow.State {
        columns.reduce(edition.rules.initialState()) { edition.rules.applying($1, to: $0) }
    }

    // MARK: - Words

    @Test func itIsNumberOneInEnamel() {
        #expect(edition.info.title == "No.1 Four in a Row")
        #expect(edition.info.material == .enamel)
        #expect(Catalogue.playable(1)?.info == edition.info)
    }

    @Test func theSideToMoveIsToldItIsTheirMove() {
        let start = play([])
        #expect(edition.status(for: .black, in: start) == "Your move.")
        #expect(edition.status(for: .white, in: start) == nil)
        #expect(edition.status(for: .white, in: play([3])) == "Your move.")
    }

    @Test func theWinnerIsToldFourInARowAndNobodyIsToldItIsTheirMove() {
        let won = play([0, 0, 1, 1, 2, 2, 3])
        #expect(edition.status(for: .black, in: won) == "Four in a row.")
        #expect(edition.status(for: .white, in: won) == nil)
    }

    @Test func aFullBoardSaysWhy() {
        #expect(edition.drawReason(in: play([])) == "The board is full.")
        #expect(edition.detail(for: .black, in: play([])) == nil)
    }

    // MARK: - The board's shape

    private let phone = CGSize(width: 343, height: 480)
    private let wide = CGSize(width: 700, height: 500)

    @Test func theBoardLiesAlongTheLongSideAtTheRatioOfTheScreens() {
        let upright = FourInARowGeometry(fitting: phone, isVertical: true)
        #expect(upright.size.height > upright.size.width)
        #expect(abs(upright.size.height / upright.size.width - edition.boardRatio) < 0.001)

        let across = FourInARowGeometry(fitting: wide, isVertical: false)
        #expect(across.size.width > across.size.height)
        #expect(abs(across.size.width / across.size.height - edition.boardRatio) < 0.001)
    }

    @Test func theBoardFitsTheSpaceItIsGiven() {
        for (size, vertical) in [(phone, true), (wide, false), (CGSize(width: 343, height: 300), true),
                                 (CGSize(width: 500, height: 200), false)] {
            let geometry = FourInARowGeometry(fitting: size, isVertical: vertical)
            #expect(geometry.size.width <= size.width + 0.001)
            #expect(geometry.size.height <= size.height + 0.001)
            let bounds = CGRect(origin: .zero, size: geometry.size).insetBy(dx: -0.001, dy: -0.001)
            #expect(bounds.contains(geometry.face))
            #expect(bounds.contains(geometry.strip))
        }
    }

    @Test func turnedOnItsSideTheStripIsOnTheLeftAndFallsRunLeft() {
        let geometry = FourInARowGeometry(fitting: phone, isVertical: true)
        // Full height, down the left edge.
        #expect(geometry.strip.minX == 0)
        #expect(geometry.strip.height == geometry.size.height)
        #expect(geometry.strip.width < geometry.cell)
        // Row 0 is against it and the open end is at the right.
        let bottom = geometry.center(column: 3, row: 0)
        let top = geometry.center(column: 3, row: 5)
        #expect(bottom.x < top.x)
        #expect(bottom.y == top.y)
        #expect(bottom.x > geometry.strip.maxX)
        // Columns run down the screen.
        #expect(geometry.center(column: 0, row: 0).y < geometry.center(column: 6, row: 0).y)
        // Pieces start their fall beyond the open end.
        #expect(geometry.dropOffset(row: 0).width > 0)
        #expect(geometry.dropOffset(row: 0).height == 0)
    }

    @Test func standingUprightTheStripIsAtTheBottomAndFallsRunDown() {
        let geometry = FourInARowGeometry(fitting: wide, isVertical: false)
        #expect(geometry.strip.maxY == geometry.size.height)
        #expect(geometry.strip.width == geometry.size.width)
        let bottom = geometry.center(column: 3, row: 0)
        let top = geometry.center(column: 3, row: 5)
        #expect(bottom.y > top.y)
        #expect(bottom.y < geometry.strip.minY)
        #expect(geometry.center(column: 0, row: 0).x < geometry.center(column: 6, row: 0).x)
        #expect(geometry.dropOffset(row: 0).height < 0)
        #expect(geometry.dropOffset(row: 0).width == 0)
        // A piece high in the board has less far to fall.
        #expect(abs(geometry.dropOffset(row: 5).height) < abs(geometry.dropOffset(row: 0).height))
    }

    @Test func everyHoleSitsInsideTheFaceWithoutTouchingItsNeighbours() {
        for (size, vertical) in [(phone, true), (wide, false)] {
            let geometry = FourInARowGeometry(fitting: size, isVertical: vertical)
            let radius = geometry.cell * FourInARowGeometry.pieceSize / 2
            for column in 0..<FourInARow.columns {
                for row in 0..<FourInARow.rows {
                    let centre = geometry.center(column: column, row: row)
                    #expect(geometry.face.insetBy(dx: radius, dy: radius).contains(centre))
                    if column + 1 < FourInARow.columns {
                        let next = geometry.center(column: column + 1, row: row)
                        #expect(hypot(next.x - centre.x, next.y - centre.y) >= radius * 2)
                    }
                }
            }
        }
    }

    // MARK: - Taps

    @Test func aTapAnywhereAlongAColumnPicksIt() {
        for (size, vertical) in [(phone, true), (wide, false)] {
            let geometry = FourInARowGeometry(fitting: size, isVertical: vertical)
            for column in 0..<FourInARow.columns {
                for row in 0..<FourInARow.rows {
                    #expect(geometry.column(at: geometry.center(column: column, row: row)) == column)
                }
                // Even in the strip's end of it.
                let area = geometry.tapArea(column: column)
                #expect(geometry.column(at: CGPoint(x: area.midX, y: area.midY)) == column)
            }
        }
    }

    @Test func columnsDoNotOverlapAndOutsideTheBoardPicksNone() {
        let geometry = FourInARowGeometry(fitting: phone, isVertical: true)
        for column in 1..<FourInARow.columns {
            let before = geometry.tapArea(column: column - 1)
            let after = geometry.tapArea(column: column)
            #expect(before.intersection(after).height == 0 || before.intersection(after).isNull)
        }
        #expect(geometry.column(at: CGPoint(x: -5, y: 10)) == nil)
        #expect(geometry.column(at: CGPoint(x: 10, y: geometry.size.height + 20)) == nil)
    }

    // MARK: - Played in a session

    private func session(_ opponents: Opponents, store: TestLibrary) -> GameSession<FourInARow> {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "FourInARowEditionTests")!)
        settings.firstMove = .takeTurns
        let session = GameSession(
            edition: 1, rules: FourInARow(hardTime: .milliseconds(50)),
            request: LaunchRequest(opponents: opponents, isTable: false),
            library: store.library, settings: settings)
        session.begin()
        return session
    }

    @Test func aTwoPlayerGameIsPlayedToAWinAndLogged() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        for column in [0, 0, 1, 1, 2, 2, 3] { game.play(column) }
        #expect(game.end == GameEnd(winner: .near, resigned: false))
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins == 1)
        // Nothing more can be played, and nothing more is logged.
        game.play(4)
        #expect(game.state.count == 7)
        #expect(store.library.rivalry(players[0], players[1]).draws == 0)
    }

    @Test func aFullColumnIsRefusedAndTheTurnStays() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        for _ in 0..<6 { game.play(0) }
        let before = game.state
        game.play(0)
        #expect(game.state == before)
        #expect(game.seatToMove == .near)
    }

    @Test func undoTakesBackTheLastDrop() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        game.play(3)
        game.play(3)
        #expect(game.canUndo(.far))
        game.undo()
        #expect(game.state.height(of: 3) == 1)
        #expect(game.seatToMove == .far)
    }

    @Test(arguments: Level.allCases)
    func theComputerAnswersWithALegalDrop(level: Level) async throws {
        let store = try TestLibrary()
        let game = session(.solo(level), store: store)
        game.play(3)
        await game.thinking?.value
        #expect(game.state.count == 2)
        #expect(game.lastMove != nil)
    }

    @Test func aSavedGameCarriesOnFromWhereItWas() throws {
        let state = play([3, 3, 4, 2])
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(FourInARow.State.self, from: data) == state)
    }
}
