import CoreGraphics
import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct ReversiEditionTests {
    let edition = ReversiEdition()
    typealias Rules = Reversi

    private func square(_ row: Int, _ column: Int) -> Int { Reversi.square(row: row, column: column) }

    private func position(_ rows: [String], toMove: Side = .black) -> Rules.State {
        var black: UInt64 = 0
        var white: UInt64 = 0
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                let bit = Reversi.bit(square(row, column))
                if character == "X" { black |= bit }
                if character == "O" { white |= bit }
            }
        }
        return Rules.State(black: black, white: white, toMove: toMove)
    }

    private let blank = "........"

    /// Black can play 0,6 or 7,2. After 0,6 white has nothing to bracket, so black plays again.
    private var passPosition: Rules.State {
        position(["X..XOO..", blank, blank, blank, "....O...", blank, blank, "XO......"])
    }

    // MARK: - Words

    @Test func itIsNumberFourOnBaize() {
        #expect(edition.info.title == "No.4 Reversi")
        #expect(edition.info.material == .baize)
        #expect(Catalogue.playable(4)?.info == edition.info)
        #expect(!edition.playersSitAtLongSides)
    }

    @Test func theSideToMoveIsToldItIsTheirMove() {
        let start = edition.rules.initialState()
        #expect(edition.status(for: .black, in: start, opponent: "Sam") == "Your move.")
        #expect(edition.status(for: .white, in: start, opponent: "Alex") == nil)
        let next = edition.rules.applying(square(2, 3), to: start)
        #expect(edition.status(for: .white, in: next, opponent: "Alex") == "Your move.")
        #expect(edition.status(for: .black, in: next, opponent: "Sam") == nil)
    }

    @Test func aPlayerWithNoMoveIsToldSoAndTheOtherIsToldPlayContinues() {
        let state = edition.rules.applying(square(0, 6), to: passPosition)
        #expect(state.note.passed == .white)
        #expect(edition.status(for: .black, in: state, opponent: "Sam") == "Sam has no move. Yours again.")
        #expect(edition.status(for: .white, in: state, opponent: "Alex") == "No move.")
    }

    @Test func theOpponentIsNamedAsTheScreenGivesIt() {
        let state = edition.rules.applying(square(0, 6), to: passPosition)
        #expect(edition.status(for: .black, in: state, opponent: "Computer") == "Computer has no move. Yours again.")
        // Asked without a name, it still says something plain.
        #expect(edition.status(for: .black, in: state) == "Your opponent has no move. Yours again.")
    }

    @Test func theNoMoveNoticeGoesOnceTheNextMoveIsMade() {
        let passed = edition.rules.applying(square(0, 6), to: passPosition)
        let after = edition.rules.applying(square(7, 2), to: passed)
        #expect(after.note.passed == nil)
        #expect(edition.status(for: .white, in: after, opponent: "Alex") != "No move.")
    }

    @Test func theWinnerIsToldMostDiscsAndTheLoserNothing() {
        let state = position(["XO......", blank, blank, blank, blank, blank, blank, blank])
        let won = edition.rules.applying(2, to: state)
        #expect(edition.rules.outcome(of: won) == .win(.black))
        #expect(edition.status(for: .black, in: won, opponent: "Sam") == "Most discs.")
        #expect(edition.status(for: .white, in: won, opponent: "Alex") == nil)
    }

    @Test func aDrawSaysNothingAndGivesItsReason() {
        let half: UInt64 = 0x0000_0000_FFFF_FFFF
        let full = Rules.State(black: half, white: ~half, toMove: .black)
        #expect(edition.rules.outcome(of: full) == .draw)
        #expect(edition.status(for: .black, in: full, opponent: "Sam") == nil)
        #expect(edition.status(for: .white, in: full, opponent: "Alex") == nil)
        #expect(edition.drawReason(in: full) == "32 discs each.")
    }

    @Test func discsAreCountedUnderEachName() {
        let start = edition.rules.initialState()
        #expect(edition.detail(for: .black, in: start) == "2 discs")
        let after = edition.rules.applying(square(2, 3), to: start)
        #expect(edition.detail(for: .black, in: after) == "4 discs")
        #expect(edition.detail(for: .white, in: after) == "1 disc")
    }

    @Test func otherEditionsAreToldTheSameWithOrWithoutTheName() {
        let fourInARow = FourInARowEdition()
        let state = fourInARow.rules.initialState()
        for side in Side.allCases {
            #expect(fourInARow.status(for: side, in: state, opponent: "Sam") == fourInARow.status(for: side, in: state))
        }
    }

    // MARK: - The board's shape

    private let phone = CGSize(width: 343, height: 480)
    private let wide = CGSize(width: 700, height: 500)
    private let small = CGSize(width: 288, height: 288)

    @Test func theBoardIsSquare() {
        #expect(edition.boardRatio == 1)
        for size in [phone, wide, small] {
            let geometry = ReversiGeometry(fitting: size)
            #expect(geometry.size.width == geometry.size.height)
        }
    }

    @Test func theBoardFitsTheSpaceItIsGiven() {
        for size in [phone, wide, small, CGSize(width: 343, height: 200), CGSize(width: 150, height: 600)] {
            let geometry = ReversiGeometry(fitting: size)
            #expect(geometry.size.width <= size.width + 0.001)
            #expect(geometry.size.height <= size.height + 0.001)
            // It is as big as the space allows.
            #expect(abs(geometry.side - min(size.width, size.height)) < 0.001)
            let bounds = CGRect(origin: .zero, size: geometry.size).insetBy(dx: -0.001, dy: -0.001)
            #expect(bounds.contains(geometry.grid))
        }
        #expect(ReversiGeometry(fitting: .zero).cell == 0)
    }

    @Test func theGridIsEightCellsAcrossWithAMarginOfBaize() {
        let geometry = ReversiGeometry(fitting: phone)
        #expect(abs(geometry.grid.width - 8 * geometry.cell) < 0.001)
        #expect(abs(geometry.grid.height - 8 * geometry.cell) < 0.001)
        #expect(abs(geometry.grid.minX - ReversiGeometry.margin * geometry.cell) < 0.001)
        #expect(abs(geometry.grid.maxX - (geometry.side - ReversiGeometry.margin * geometry.cell)) < 0.001)
    }

    @Test func squaresRunAlongTheRowsFromTheTopLeft() {
        let geometry = ReversiGeometry(fitting: phone)
        #expect(geometry.center(of: 0).x < geometry.center(of: 1).x)
        #expect(geometry.center(of: 0).y == geometry.center(of: 1).y)
        #expect(geometry.center(of: 0).y < geometry.center(of: 8).y)
        #expect(geometry.center(of: 0).x == geometry.center(of: 8).x)
        #expect(geometry.rect(of: 0).minX == geometry.grid.minX)
        #expect(geometry.rect(of: 0).minY == geometry.grid.minY)
        #expect(abs(geometry.rect(of: 63).maxX - geometry.grid.maxX) < 0.001)
        #expect(abs(geometry.rect(of: 63).maxY - geometry.grid.maxY) < 0.001)
    }

    @Test func theSquaresTileTheGridWithoutGapsOrOverlaps() {
        for size in [phone, wide, small] {
            let geometry = ReversiGeometry(fitting: size)
            var area: CGFloat = 0
            for square in 0 ..< 64 {
                let rect = geometry.rect(of: square)
                area += rect.width * rect.height
                #expect(geometry.grid.insetBy(dx: -0.001, dy: -0.001).contains(rect))
                if square % 8 < 7 {
                    #expect(abs(geometry.rect(of: square + 1).minX - rect.maxX) < 0.001)
                }
                if square < 56 {
                    #expect(abs(geometry.rect(of: square + 8).minY - rect.maxY) < 0.001)
                }
            }
            #expect(abs(area - geometry.grid.width * geometry.grid.height) < 0.01)
        }
    }

    @Test func aDiscAndADotSitInsideTheirSquareAndDoNotTouchTheNext() {
        let geometry = ReversiGeometry(fitting: phone)
        let disc = geometry.cell * ReversiGeometry.discSize
        let dot = geometry.cell * ReversiGeometry.dotSize
        #expect(disc < geometry.cell)
        #expect(dot < disc)
        let a = geometry.center(of: 27)
        let b = geometry.center(of: 28)
        #expect(hypot(b.x - a.x, b.y - a.y) > disc)
    }

    @Test func everySquareIsBigEnoughToTapOnTheSmallestPhone() {
        // The SE leaves about 288 points of width for the board.
        #expect(ReversiGeometry(fitting: small).cell >= 33)
    }

    // MARK: - Taps

    @Test func aTapAnywhereInASquarePicksIt() {
        for size in [phone, wide, small] {
            let geometry = ReversiGeometry(fitting: size)
            for square in 0 ..< 64 {
                let rect = geometry.rect(of: square)
                #expect(geometry.square(at: geometry.center(of: square)) == square)
                #expect(geometry.square(at: CGPoint(x: rect.minX + 0.5, y: rect.minY + 0.5)) == square)
                #expect(geometry.square(at: CGPoint(x: rect.maxX - 0.5, y: rect.maxY - 0.5)) == square)
            }
        }
    }

    @Test func aTapOnTheMarginOrOutsideTheBoardPicksNothing() {
        let geometry = ReversiGeometry(fitting: phone)
        #expect(geometry.square(at: CGPoint(x: 1, y: 1)) == nil)
        #expect(geometry.square(at: CGPoint(x: geometry.side / 2, y: 1)) == nil)
        #expect(geometry.square(at: CGPoint(x: geometry.side - 1, y: geometry.side / 2)) == nil)
        #expect(geometry.square(at: CGPoint(x: -10, y: -10)) == nil)
        #expect(geometry.square(at: CGPoint(x: geometry.side + 10, y: 40)) == nil)
        #expect(ReversiGeometry(fitting: .zero).square(at: .zero) == nil)
    }

    @Test func squaresAreNamedByRowAndColumnFromOne() {
        #expect(ReversiGeometry.name(of: 0) == "Row 1, column 1")
        #expect(ReversiGeometry.name(of: square(2, 3)) == "Row 3, column 4")
        #expect(ReversiGeometry.name(of: 63) == "Row 8, column 8")
    }

    // MARK: - Played in a session

    private func session(
        _ opponents: Opponents, store: TestLibrary, resume: Rules.State? = nil, blackSeat: Seat = .near,
        think: GameSession<Reversi>.Think? = nil
    ) throws -> GameSession<Reversi> {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "ReversiEditionTests")!)
        settings.firstMove = .takeTurns
        let snapshot = try resume.map {
            SavedSnapshot(edition: 4, opponents: opponents, blackSeat: blackSeat, isTable: false,
                          state: try JSONEncoder().encode($0), savedAt: Date())
        }
        let session = GameSession(
            edition: 4, rules: Reversi(hardTime: .milliseconds(30)),
            request: LaunchRequest(opponents: opponents, isTable: false, resume: snapshot),
            library: store.library, settings: settings, think: think)
        session.begin()
        return session
    }

    @Test func aTapOnASquareThatIsNotLegalIsRefusedAndTheTurnStays() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        let before = game.state
        let seat = game.seatToMove
        game.play(0)
        game.play(square(3, 3))
        #expect(game.state == before)
        #expect(game.seatToMove == seat)
    }

    @Test func aLegalMoveTurnsDiscsAndPassesTheTurn() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        let first = game.seatToMove
        game.play(square(2, 3))
        #expect(game.state.count(of: .black) == 4)
        #expect(game.seatToMove == first.other)
        #expect(game.lastMove == square(2, 3))
    }

    @Test func aPlayerWithNoMoveKeepsTheTurnForTheSameSeat() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store,
                               resume: passPosition, blackSeat: .near)
        #expect(game.seatToMove == .near)
        game.play(square(0, 6))
        // White has nothing to play, so it is still the near seat's turn.
        #expect(game.seatToMove == .near)
        #expect(game.end == nil)
        game.play(square(7, 2))
        #expect(game.end == GameEnd(winner: .near, resigned: false))
    }

    @Test func undoAfterAPassGoesBackToBeforeTheMoveThatCausedIt() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store,
                               resume: passPosition, blackSeat: .near)
        game.play(square(0, 6))
        #expect(game.canUndo(.near))
        game.undo()
        #expect(game.state == passPosition)
        #expect(game.seatToMove == .near)
        #expect(game.state.note.passed == nil)
    }

    @Test func aWholeGameEndsAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        var previous = game.seatToMove
        while game.end == nil {
            let moves = game.rules.legalMoves(in: game.state)
            #expect(!moves.isEmpty)
            game.play(moves[0])
            if game.state.note.passed != nil { #expect(game.seatToMove == previous) }
            previous = game.seatToMove
        }
        #expect(game.state.count(of: .black) + game.state.count(of: .white) <= 64)
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins + rivalry.draws == 1)
        // Nothing more can be played, and nothing more is logged.
        let before = game.state
        game.play(0)
        #expect(game.state == before)
        #expect(store.library.rivalry(players[0], players[1]).firstWins
                + store.library.rivalry(players[0], players[1]).secondWins
                + store.library.rivalry(players[0], players[1]).draws == 1)
    }

    @Test(arguments: Level.allCases)
    func theComputerAnswersWithALegalMove(level: Level) async throws {
        let store = try TestLibrary()
        let game = try session(.solo(level), store: store)
        if game.isComputerTurn { await game.thinking?.value }
        let before = game.state
        game.play(game.rules.legalMoves(in: game.state)[0])
        let afterYou = game.state
        if game.isComputerTurn { await game.thinking?.value }
        #expect(game.state != afterYou || !game.isComputerTurn)
        #expect(game.state != before)
        #expect(game.state.black & game.state.white == 0)
    }

    @Test func theComputerPlaysAgainWhenYouHaveNoMove() async throws {
        let store = try TestLibrary()
        let rules = Reversi()
        // The computer is black. Its first move leaves you, white, with nothing to play.
        let think: GameSession<Reversi>.Think = { state, _ in
            state.count(of: .white) == 4 ? 6 : rules.legalMoves(in: state).first
        }
        let game = try session(.solo(.easy), store: store, resume: passPosition, blackSeat: .far, think: think)
        #expect(game.isComputerTurn)
        while let thinking = game.thinking { await thinking.value }
        // It played 0,6, was told you had no move, and played 7,2 as well.
        #expect(game.state.count(of: .white) == 1)
        #expect(game.end == GameEnd(winner: .far, resigned: false))
    }

    @Test func aSavedGameComesBackWithTheNoticeThatYouAreToldOf() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let passed = edition.rules.applying(square(0, 6), to: passPosition)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: passed)
        #expect(game.state == passed)
        #expect(game.state.note.passed == .white)
        #expect(edition.status(for: .black, in: game.state, opponent: "Sam") == "Sam has no move. Yours again.")
    }
}
