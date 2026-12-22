import CoreGraphics
import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct DraughtsEditionTests {
    let edition = DraughtsEdition()
    typealias Rules = Draughts

    private let phone = CGSize(width: 343, height: 480)
    private let wide = CGSize(width: 700, height: 500)
    private let small = CGSize(width: 288, height: 288)

    private func sq(_ row: Int, _ column: Int) -> Int { Rules.square(row: row, column: column) }

    private func move(_ from: (Int, Int), _ to: (Int, Int)) -> Rules.Move {
        Rules.Move(from: sq(from.0, from.1), to: sq(to.0, to.1))
    }

    /// x is a black man, X a black king, o a white man, O a white king.
    private func position(_ rows: [String], toMove: Side = .black, quiet: Int = 0) -> Rules.State {
        var state = Rules.State(black: 0, white: 0, toMove: toMove, quiet: quiet)
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                let bit = Rules.bit(sq(row, column))
                switch character {
                case "x": state.black |= bit
                case "X": state.black |= bit; state.kings |= bit
                case "o": state.white |= bit
                case "O": state.white |= bit; state.kings |= bit
                default: break
                }
            }
        }
        return state
    }

    private func play(_ moves: [Rules.Move], from start: Rules.State? = nil) -> Rules.State {
        var state = start ?? edition.rules.initialState()
        for move in moves { state = edition.rules.applying(move, to: state) }
        return state
    }

    /// Black at (6,3) can jump (5,2) and then (3,2).
    private var doubleJump: Rules.State {
        position([
            "........", "........", "........", "..o.....",
            "........", "..o.....", "...x....", "........",
        ])
    }

    /// Black has a capture on.
    private var captureOn: Rules.State {
        position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "........", ".......x",
        ])
    }

    // MARK: - Words

    @Test func itIsNumberSixOnWalnut() {
        #expect(edition.info.number == 6)
        #expect(edition.info.material == .walnut)
        #expect(Catalogue.playable(6)?.info == edition.info)
        #expect(!edition.playersSitAtLongSides)
    }

    @Test func theSideToMoveIsToldItIsTheirMove() {
        let start = edition.rules.initialState()
        #expect(edition.status(for: .black, in: start, opponent: "Sam") == "Your move.")
        #expect(edition.status(for: .white, in: start, opponent: "Alex") == nil)
        let next = edition.rules.applying(move((5, 0), (4, 1)), to: start)
        #expect(edition.status(for: .white, in: next, opponent: "Alex") == "Your move.")
        #expect(edition.status(for: .black, in: next, opponent: "Sam") == nil)
        #expect(edition.status(for: .black, in: start) == "Your move.")
    }

    @Test func aCaptureThatMustBeMadeIsSaid() {
        #expect(edition.status(for: .black, in: captureOn, opponent: "Sam") == "Your move. A capture is on.")
        #expect(edition.status(for: .white, in: captureOn, opponent: "Alex") == nil)
    }

    @Test func aRunOfJumpsIsToldToKeepJumping() {
        let first = edition.rules.applying(move((6, 3), (4, 1)), to: doubleJump)
        #expect(edition.status(for: .black, in: first, opponent: "Sam") == "Keep jumping.")
        #expect(edition.status(for: .white, in: first, opponent: "Alex") == nil)
    }

    @Test func aCrowningIsToldToTheCrownedSideWhileTheOtherReplies() {
        let state = position([
            "........", ".x......", "........", "........",
            "........", "o.....o.", "........", "........",
        ])
        let crowned = edition.rules.applying(move((1, 1), (0, 0)), to: state)
        #expect(edition.status(for: .black, in: crowned, opponent: "Sam") == "Crowned.")
        #expect(edition.status(for: .white, in: crowned, opponent: "Alex") == "Your move.")
        // Once the reply is made, it is gone.
        let next = edition.rules.applying(edition.rules.legalMoves(in: crowned)[0], to: crowned)
        #expect(edition.status(for: .black, in: next, opponent: "Sam") != "Crowned.")
    }

    @Test func theWinnerIsToldWhyAndTheLoserNothing() {
        let wiped = play([move((4, 3), (2, 1))], from: position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "........", "........",
        ]))
        #expect(edition.status(for: .black, in: wiped, opponent: "Sam") == "Sam has no pieces left.")
        #expect(edition.status(for: .white, in: wiped, opponent: "Alex") == nil)
        let blocked = position([
            "........", "........", "........", "........",
            "........", "........", "........", "...o....",
        ], toMove: .white)
        #expect(edition.status(for: .black, in: blocked, opponent: "Sam") == "Sam has no move.")
        #expect(edition.status(for: .white, in: blocked, opponent: "Alex") == nil)
    }

    @Test func aDrawSaysNothingToEitherSideAndGivesItsReason() {
        let drawn = position([
            "........", "........", "........", "........",
            "........", "........", "........", "......XO",
        ], quiet: 80)
        #expect(edition.rules.outcome(of: drawn) == .draw)
        #expect(edition.status(for: .black, in: drawn, opponent: "Sam") == nil)
        #expect(edition.status(for: .white, in: drawn, opponent: "Alex") == nil)
        #expect(edition.drawReason(in: drawn) == "Forty moves each without a capture or a crowning.")
    }

    @Test func eachSideCountsThePiecesItHasTaken() {
        let start = edition.rules.initialState()
        #expect(edition.detail(for: .black, in: start) == nil)
        #expect(edition.detail(for: .white, in: start) == nil)
        var some = start
        some.white &= ~Rules.bit(sq(0, 1))
        #expect(edition.detail(for: .black, in: some) == "1 taken")
        some.white &= ~Rules.bit(sq(0, 3))
        #expect(edition.detail(for: .black, in: some) == "2 taken")
        #expect(edition.detail(for: .white, in: some) == nil)
    }

    // MARK: - Geometry

    @Test func theBoardIsSquare() {
        #expect(edition.boardRatio == 1)
        for size in [phone, wide, small] {
            let geometry = DraughtsGeometry(fitting: size)
            #expect(geometry.size.width == geometry.size.height)
        }
    }

    @Test func theBoardFitsTheSpaceItIsGiven() {
        for size in [phone, wide, small, CGSize(width: 343, height: 200), CGSize(width: 150, height: 600)] {
            let geometry = DraughtsGeometry(fitting: size)
            #expect(geometry.size.width <= size.width + 0.001)
            #expect(geometry.size.height <= size.height + 0.001)
            #expect(abs(geometry.side - min(size.width, size.height)) < 0.001)
            let bounds = CGRect(origin: .zero, size: geometry.size).insetBy(dx: -0.001, dy: -0.001)
            #expect(bounds.contains(geometry.grid))
        }
        #expect(DraughtsGeometry(fitting: .zero).cell == 0)
    }

    @Test func theGridIsEightCellsAcrossWithAThinMarginOfWalnut() {
        let geometry = DraughtsGeometry(fitting: phone)
        #expect(abs(geometry.grid.width - 8 * geometry.cell) < 0.001)
        #expect(abs(geometry.grid.minX - DraughtsGeometry.margin * geometry.cell) < 0.001)
        #expect(DraughtsGeometry.margin < 0.1)
    }

    @Test func everySquareIsBigEnoughToTapOnTheSmallestPhone() {
        // The SE leaves about 288 points of width for the board.
        #expect(DraughtsGeometry(fitting: small).cell >= 34)
    }

    @Test func squaresTileTheGridWithoutOverlap() {
        let geometry = DraughtsGeometry(fitting: phone)
        var area: CGFloat = 0
        for square in 0 ..< 64 {
            let rect = geometry.rect(of: square)
            #expect(geometry.grid.insetBy(dx: -0.001, dy: -0.001).contains(rect))
            area += rect.width * rect.height
        }
        #expect(abs(area - geometry.grid.width * geometry.grid.height) < 0.01)
        for first in 0 ..< 64 {
            for second in (first + 1) ..< 64 {
                let overlap = geometry.rect(of: first).intersection(geometry.rect(of: second))
                #expect(overlap.isNull || overlap.width * overlap.height < 0.001)
            }
        }
    }

    @Test func blackStartsAtTheBottomAndWhiteAtTheTop() {
        let geometry = DraughtsGeometry(fitting: phone)
        #expect(geometry.center(of: sq(7, 0)).y > geometry.center(of: sq(0, 1)).y)
        #expect(geometry.center(of: sq(7, 0)).x < geometry.center(of: sq(7, 2)).x)
    }

    @Test func turnedRoundTheBoardPutsBlackAtTheTop() {
        let up = DraughtsGeometry(fitting: phone)
        let turned = DraughtsGeometry(fitting: phone, isTurned: true)
        #expect(turned.center(of: sq(7, 0)).y < turned.center(of: sq(0, 1)).y)
        for square in 0 ..< 64 {
            let a = up.center(of: square)
            let b = turned.center(of: 63 - square)
            #expect(abs(a.x - b.x) < 0.001 && abs(a.y - b.y) < 0.001)
        }
        // The dark squares stay dark, whichever way the board faces.
        for square in 0 ..< 64 {
            let place = turned.place(of: square)
            #expect((place.row + place.column) % 2 == (Rules.row(of: square) + Rules.column(of: square)) % 2)
        }
    }

    @Test func aTapAnywhereInASquarePicksIt() {
        for size in [phone, wide, small] {
            for turned in [false, true] {
                let geometry = DraughtsGeometry(fitting: size, isTurned: turned)
                for square in 0 ..< 64 {
                    let rect = geometry.rect(of: square)
                    #expect(geometry.square(at: geometry.center(of: square)) == square)
                    #expect(geometry.square(at: CGPoint(x: rect.minX + 0.5, y: rect.minY + 0.5)) == square)
                    #expect(geometry.square(at: CGPoint(x: rect.maxX - 0.5, y: rect.maxY - 0.5)) == square)
                }
            }
        }
    }

    @Test func aTapOutsideTheGridPicksNothing() {
        let geometry = DraughtsGeometry(fitting: phone)
        #expect(geometry.square(at: CGPoint(x: -10, y: -10)) == nil)
        #expect(geometry.square(at: CGPoint(x: geometry.side + 10, y: 40)) == nil)
        #expect(DraughtsGeometry(fitting: .zero).square(at: .zero) == nil)
    }

    @Test func aPieceFitsInsideItsSquareAndAKingsLowerPieceStillDoes() {
        let geometry = DraughtsGeometry(fitting: phone)
        let piece = geometry.cell * DraughtsGeometry.pieceSize
        let step = geometry.cell * DraughtsGeometry.kingStep
        #expect(piece + step < geometry.cell)
    }

    @Test func squaresAreNamedFromBlacksSide() {
        #expect(DraughtsGeometry.name(of: sq(7, 0)) == "Row 1, column 1")
        #expect(DraughtsGeometry.name(of: sq(0, 7)) == "Row 8, column 8")
        #expect(Set((0 ..< 64).map { DraughtsGeometry.name(of: $0) }).count == 64)
    }

    // MARK: - Following the pieces

    @Test func aPieceThatMovesKeepsItsIdentity() {
        let before = edition.rules.initialState()
        let tracker = DraughtsTracker(before)
        let first = tracker.ids(for: before)
        let after = edition.rules.applying(move((5, 2), (4, 3)), to: before)
        let next = tracker.ids(for: after)
        #expect(next[sq(4, 3)] == first[sq(5, 2)])
        #expect(next[sq(5, 2)] == nil)
        for (square, id) in first where square != sq(5, 2) { #expect(next[square] == id) }
    }

    @Test func aJumpingPieceKeepsItsIdentityAndATakenPieceIsGoneOnceTheTurnEnds() {
        let before = doubleJump
        let tracker = DraughtsTracker(before)
        let first = tracker.ids(for: before)
        let one = edition.rules.applying(move((6, 3), (4, 1)), to: before)
        let ids1 = tracker.ids(for: one)
        #expect(ids1[sq(4, 1)] == first[sq(6, 3)])
        // The piece jumped is still there, with the same identity.
        #expect(ids1[sq(5, 2)] == first[sq(5, 2)])
        let two = edition.rules.applying(move((4, 1), (2, 3)), to: one)
        let ids2 = tracker.ids(for: two)
        #expect(ids2[sq(2, 3)] == first[sq(6, 3)])
        #expect(ids2.count == 1)
    }

    @Test func aKingKeepsTheIdentityOfTheManThatWasCrowned() {
        let state = position([
            "........", ".x......", "........", "........",
            "........", "........", "........", "o.......",
        ])
        let tracker = DraughtsTracker(state)
        let first = tracker.ids(for: state)
        let after = edition.rules.applying(move((1, 1), (0, 0)), to: state)
        #expect(tracker.ids(for: after)[sq(0, 0)] == first[sq(1, 1)])
    }

    @Test func askingAgainForTheSamePositionChangesNothing() {
        let state = edition.rules.initialState()
        let tracker = DraughtsTracker(state)
        let once = tracker.ids(for: state)
        #expect(tracker.ids(for: state) == once)
    }

    @Test func jumpingToAnotherPositionGivesEveryPieceAnIdentityWithoutClashes() {
        let tracker = DraughtsTracker(edition.rules.initialState())
        _ = tracker.ids(for: edition.rules.initialState())
        let ids = tracker.ids(for: doubleJump)
        #expect(ids.count == 3)
        #expect(Set(ids.values).count == 3)
    }

    // MARK: - Played in a session

    private func session(
        _ opponents: Opponents, store: TestLibrary, resume: Rules.State? = nil, blackSeat: Seat = .near,
        think: GameSession<Draughts>.Think? = nil
    ) throws -> GameSession<Draughts> {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "DraughtsEditionTests")!)
        settings.firstMove = .takeTurns
        let snapshot = try resume.map {
            SavedSnapshot(edition: 6, opponents: opponents, blackSeat: blackSeat, isTable: false,
                          state: try JSONEncoder().encode($0), savedAt: Date())
        }
        let session = GameSession(
            edition: 6, rules: Draughts(hardTime: .milliseconds(30)),
            request: LaunchRequest(opponents: opponents, isTable: false, resume: snapshot),
            library: store.library, settings: settings, think: think)
        session.begin()
        return session
    }

    @Test func aMoveThatIsNotLegalIsRefusedAndTheTurnStays() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        let before = game.state
        game.play(move((5, 0), (3, 2)))
        game.play(move((2, 1), (3, 0)))
        game.play(move((5, 0), (5, 2)))
        #expect(game.state == before)
        #expect(game.seatToMove == .near)
    }

    @Test func aCaptureThatMustBeMadeRefusesASlide() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: captureOn)
        let before = game.state
        game.play(move((7, 7), (6, 6)))
        #expect(game.state == before)
        game.play(move((4, 3), (2, 1)))
        #expect(game.state.piece(at: sq(2, 1)) == .black)
    }

    @Test func aRunOfJumpsKeepsTheTurnForTheSameSeatUntilItEnds() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: doubleJump)
        game.play(move((6, 3), (4, 1)))
        #expect(game.seatToMove == .near)
        // Nothing but the next jump is accepted.
        let mid = game.state
        game.play(move((4, 1), (3, 0)))
        #expect(game.state == mid)
        game.play(move((4, 1), (2, 3)))
        #expect(game.seatToMove == .far)
        #expect(game.end == GameEnd(winner: .near, resigned: false))
    }

    @Test func undoAfterAJumpGoesBackOneStepOfTheRun() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: doubleJump)
        game.play(move((6, 3), (4, 1)))
        #expect(game.canUndo(.near))
        game.undo()
        #expect(game.state == doubleJump)
        #expect(game.state.jumper == nil)
        #expect(game.seatToMove == .near)
    }

    @Test func aGameWonByTakingTheLastPieceEndsAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let start = position([
            "........", "........", "........", "..o.....",
            "...x....", "........", "........", "........",
        ])
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: start)
        game.play(move((4, 3), (2, 1)))
        #expect(game.end == GameEnd(winner: .near, resigned: false))
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins + rivalry.draws == 1)
        let before = game.state
        game.play(move((2, 1), (1, 0)))
        #expect(game.state == before)
    }

    @Test func aWholeGameEndsAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        var plies = 0
        while game.end == nil && plies < 4000 {
            let moves = game.rules.legalMoves(in: game.state)
            #expect(!moves.isEmpty)
            game.play(moves[0])
            plies += 1
        }
        #expect(game.end != nil)
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins + rivalry.draws == 1)
    }

    @Test func aDrawnGameIsLoggedAsADraw() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let start = position([
            "........", "........", "........", "........",
            "........", "........", "........", "X.....O.",
        ], quiet: 79)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: start)
        game.play(move((7, 0), (6, 1)))
        #expect(game.end == GameEnd(winner: nil, resigned: false))
        #expect(store.library.rivalry(players[0], players[1]).draws == 1)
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

    @Test func theComputerGoesOnWithItsRunOfJumps() async throws {
        let store = try TestLibrary()
        // The computer is black and has a double jump to make.
        let game = try session(.solo(.easy), store: store, resume: doubleJump, blackSeat: .far)
        while let thinking = game.thinking { await thinking.value }
        #expect(game.state.white == 0)
        #expect(game.end?.winner == .far)
    }

    @Test func aSavedRunComesBackStillWaitingForTheNextJump() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let mid = play([move((6, 3), (4, 1))], from: doubleJump)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: mid)
        #expect(game.state.jumper == sq(4, 1))
        #expect(game.seatToMove == .near)
        #expect(edition.status(for: .black, in: game.state, opponent: "Sam") == "Keep jumping.")
        game.play(move((4, 1), (2, 3)))
        #expect(game.state.white == 0)
    }
}
