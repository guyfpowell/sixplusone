import CoreGraphics
import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct DotsAndBoxesEditionTests {
    let edition = DotsAndBoxesEdition()
    typealias Rules = DotsAndBoxes

    private func across(_ row: Int, _ column: Int) -> Int { Rules.across(row: row, column: column) }
    private func down(_ row: Int, _ column: Int) -> Int { Rules.down(row: row, column: column) }

    private func play(_ lines: [Int]) -> Rules.State {
        lines.reduce(edition.rules.initialState()) { edition.rules.applying($1, to: $0) }
    }

    // MARK: - Words

    @Test func itIsNumberTwoOnPaper() {
        #expect(edition.info.title == "No.2 Dots and Boxes")
        #expect(edition.info.material == .paper)
        #expect(Catalogue.playable(2)?.info == edition.info)
    }

    @Test func theSideToMoveIsToldItIsTheirMove() {
        let start = play([])
        #expect(edition.status(for: .black, in: start) == "Your move.")
        #expect(edition.status(for: .white, in: start) == nil)
        #expect(edition.status(for: .white, in: play([across(0, 0)])) == "Your move.")
    }

    @Test func aBoxMeansGoAgain() {
        let state = play([across(0, 0), across(5, 4), down(0, 0), across(5, 3), across(1, 0), across(2, 2), down(0, 1)])
        #expect(edition.status(for: .black, in: state) == "Box. Go again.")
        #expect(edition.status(for: .white, in: state) == nil)
        // The next line, if it makes no box, passes the turn: "Your move." is the other player's.
        let after = edition.rules.applying(across(3, 3), to: state)
        #expect(edition.status(for: .black, in: after) == nil)
        #expect(edition.status(for: .white, in: after) == "Your move.")
    }

    @Test func eachPlayersBoxesAreCountedUnderTheirName() {
        let state = play([across(0, 0), across(5, 4), down(0, 0), across(5, 3), across(1, 0), across(2, 2), down(0, 1)])
        #expect(edition.detail(for: .black, in: state) == "1 box")
        #expect(edition.detail(for: .white, in: state) == "0 boxes")
        #expect(edition.detail(for: .black, in: play([])) == "0 boxes")
    }

    @Test func theWinnerHasTheMostBoxes() {
        var state = Rules.State(lines: ((1 << 60) - 1) & ~(1 << 59))
        state.black = 0b1_1111_1111_1111 >> 1   // 12 boxes
        state.white = ((1 << 12) - 1) << 12     // 12 boxes
        state = edition.rules.applying(59, to: state)
        #expect(edition.status(for: .black, in: state) == "Most boxes.")
        #expect(edition.status(for: .white, in: state) == nil)
    }

    @Test func playersWhoShareAnInitialAreToldApartByTwoLetters() {
        #expect(Initials.marks("Alex", "Sam") == ("A", "S"))
        #expect(Initials.marks("Alex", "Anna") == ("Al", "An"))
        #expect(Initials.marks("You", "Computer") == ("Y", "C"))
        #expect(Initials.marks("alex", "Sam").black == "A")
    }

    // MARK: - The board's shape

    private let phone = CGSize(width: 323, height: 480)
    private let wide = CGSize(width: 700, height: 500)

    @Test func theBoardIsSquareAndFitsTheSpaceItIsGiven() {
        for size in [phone, wide, CGSize(width: 300, height: 200), CGSize(width: 280, height: 280)] {
            let geometry = DotsAndBoxesGeometry(fitting: size)
            #expect(geometry.size.width == geometry.size.height)
            #expect(geometry.size.width <= min(size.width, size.height) + 0.001)
            #expect(geometry.size.width > min(size.width, size.height) - 0.001)
        }
    }

    @Test func theSixBySixDotsSitInsideThePaperAtEvenGaps() {
        let geometry = DotsAndBoxesGeometry(fitting: phone)
        let first = geometry.dot(row: 0, column: 0)
        let last = geometry.dot(row: 5, column: 5)
        #expect(abs(first.x - (geometry.side - last.x)) < 0.001)
        #expect(abs((last.x - first.x) / 5 - geometry.spacing) < 0.001)
        #expect(geometry.lastLineWidth > geometry.lineWidth)
        #expect(geometry.lineWidth > geometry.dotDiameter / 2)
    }

    // MARK: - Taps

    @Test func tappingTheMiddleOfALinePicksThatLine() {
        for size in [phone, wide] {
            let geometry = DotsAndBoxesGeometry(fitting: size)
            for line in 0..<Rules.lineCount {
                #expect(geometry.line(at: geometry.midpoint(of: line)) == line)
            }
        }
    }

    @Test func tappingAnywhereInsideABoxPicksOneOfItsSides() {
        let geometry = DotsAndBoxesGeometry(fitting: phone)
        for box in 0..<Rules.boxCount {
            let frame = geometry.box(box)
            for (x, y) in [(0.2, 0.5), (0.8, 0.5), (0.5, 0.2), (0.5, 0.8), (0.3, 0.3), (0.7, 0.7)] {
                let point = CGPoint(x: frame.minX + frame.width * x, y: frame.minY + frame.height * y)
                let line = geometry.line(at: point)
                #expect(line != nil && Rules.sides(of: box).contains(line!))
            }
        }
    }

    @Test func aTapNearAnEdgeOfABoxPicksThatEdge() {
        let geometry = DotsAndBoxesGeometry(fitting: phone)
        let frame = geometry.box(12) // the middle box
        let top = CGPoint(x: frame.midX, y: frame.minY + 6)
        let right = CGPoint(x: frame.maxX - 6, y: frame.midY)
        #expect(geometry.line(at: top) == across(2, 2))
        #expect(geometry.line(at: right) == down(2, 3))
    }

    @Test func aTapOffTheBoardPicksNothing() {
        let geometry = DotsAndBoxesGeometry(fitting: phone)
        #expect(geometry.line(at: CGPoint(x: -20, y: 100)) == nil)
        #expect(geometry.line(at: CGPoint(x: 100, y: geometry.side + 30)) == nil)
    }

    // MARK: - Played in a session

    private func session(_ opponents: Opponents, store: TestLibrary) -> GameSession<DotsAndBoxes> {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "DotsAndBoxesEditionTests")!)
        settings.firstMove = .takeTurns
        let session = GameSession(
            edition: 2, rules: DotsAndBoxes(hardTime: .milliseconds(50)),
            request: LaunchRequest(opponents: opponents, isTable: false),
            library: store.library, settings: settings)
        session.begin()
        return session
    }

    @Test func aBoxGivesTheSamePlayerAnotherLine() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        let first = game.seatToMove
        for line in [across(0, 0), across(5, 4), down(0, 0), across(5, 3), across(1, 0), across(2, 2)] { game.play(line) }
        #expect(game.seatToMove == first)
        game.play(down(0, 1))
        #expect(game.state.boxes(of: game.side(of: first)) == 1)
        #expect(game.seatToMove == first)
        game.play(across(3, 3))
        #expect(game.seatToMove == first.other)
    }

    @Test func aLineAlreadyDrawnIsRefused() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        game.play(across(0, 0))
        let before = game.state
        game.play(across(0, 0))
        #expect(game.state == before)
    }

    @Test func undoTakesBackABoxAndGivesItBackToTheLine() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        let first = game.seatToMove
        for line in [across(0, 0), across(5, 4), down(0, 0), across(5, 3), across(1, 0), across(2, 2), down(0, 1)] {
            game.play(line)
        }
        #expect(game.state.boxes(of: game.side(of: first)) == 1)
        #expect(game.canUndo(first))
        game.undo()
        #expect(game.state.boxes(of: game.side(of: first)) == 0)
        #expect(!game.state.isDrawn(down(0, 1)))
        #expect(game.seatToMove == first)
    }

    @Test func aWholeGameEndsWithAWinnerAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = session(.pair(near: players[0], far: players[1]), store: store)
        while game.end == nil { game.play(game.rules.legalMoves(in: game.state)[0]) }
        #expect(game.end?.winner != nil)
        #expect(game.state.boxes(of: .black) + game.state.boxes(of: .white) == 25)
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins == 1)
        #expect(rivalry.draws == 0)
    }

    @Test(arguments: Level.allCases)
    func theComputerAnswersWithALegalLine(level: Level) async throws {
        let store = try TestLibrary()
        let game = session(.solo(level), store: store)
        if game.isComputerTurn { await game.thinking?.value }
        let before = game.state.lines.nonzeroBitCount
        game.play(across(0, 0))
        await game.thinking?.value
        #expect(game.state.lines.nonzeroBitCount == before + 2)
        #expect(game.lastMove != nil)
    }

    @Test func aSavedGameCarriesOnFromWhereItWas() throws {
        let state = play([across(0, 0), down(0, 0), across(1, 0), down(0, 1)])
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(Rules.State.self, from: data)
        #expect(decoded == state)
        #expect(decoded.isGoingAgain == state.isGoingAgain)
        #expect(decoded.owner(of: 0) == state.owner(of: 0))
    }
}
