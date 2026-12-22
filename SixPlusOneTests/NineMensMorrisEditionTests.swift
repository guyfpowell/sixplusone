import CoreGraphics
import Foundation
import SixPlusOneEngine
import Testing
@testable import SixPlusOne

struct NineMensMorrisEditionTests {
    let edition = NineMensMorrisEdition()
    typealias Rules = NineMensMorris

    private func mask(_ points: [Int]) -> UInt32 { points.reduce(0) { $0 | Rules.bit($1) } }

    private func board(
        black: [Int], white: [Int], toMove: Side = .black,
        blackToPlace: Int = 0, whiteToPlace: Int = 0, mustRemove: Bool = false, quiet: Int = 0
    ) -> Rules.State {
        Rules.State(black: mask(black), white: mask(white), blackToPlace: blackToPlace,
                    whiteToPlace: whiteToPlace, toMove: toMove, mustRemove: mustRemove, quiet: quiet)
    }

    private func play(_ moves: [Rules.Move], from start: Rules.State? = nil) -> Rules.State {
        var state = start ?? edition.rules.initialState()
        for move in moves { state = edition.rules.applying(move, to: state) }
        return state
    }

    // Eighteen placings with no mill, leaving 18 to 23 empty.
    private let blackPlacings = [0, 2, 4, 6, 9, 11, 13, 15, 17]
    private let whitePlacings = [1, 3, 5, 7, 8, 10, 12, 14, 16]

    private var placed: Rules.State {
        play((0 ..< 9).flatMap { [Rules.Move.place(blackPlacings[$0]), .place(whitePlacings[$0])] })
    }

    // MARK: - Words

    @Test func itIsNumberFiveOnSlate() {
        #expect(edition.info.title == "No.5 Nine Men’s Morris")
        #expect(edition.info.material == .slate)
        #expect(Catalogue.playable(5)?.info == edition.info)
        #expect(!edition.playersSitAtLongSides)
    }

    @Test func whilePlacingTheSideToMoveIsToldItIsTheirMove() {
        let start = edition.rules.initialState()
        #expect(edition.status(for: .black, in: start, opponent: "Sam") == "Your move.")
        #expect(edition.status(for: .white, in: start, opponent: "Alex") == nil)
        let next = edition.rules.applying(.place(0), to: start)
        #expect(edition.status(for: .white, in: next, opponent: "Alex") == "Your move.")
        #expect(edition.status(for: .black, in: next, opponent: "Sam") == nil)
    }

    @Test func whileMovingTheSideToMoveIsToldToMoveAPiece() {
        let state = placed
        #expect(edition.status(for: .black, in: state, opponent: "Sam") == "Move a piece.")
        #expect(edition.status(for: .white, in: state, opponent: "Alex") == nil)
    }

    @Test func aSideDownToThreeIsToldItCanFly() {
        let state = board(black: [0, 5, 12], white: [20, 21, 22, 23])
        #expect(edition.status(for: .black, in: state, opponent: "Sam") == "Your move. You can fly.")
        #expect(edition.status(for: .white, in: state, opponent: "Alex") == nil)
        // The side that still slides is not told it can fly.
        let other = board(black: [0, 5, 12], white: [20, 21, 22, 23], toMove: .white)
        #expect(edition.status(for: .white, in: other, opponent: "Alex") == "Move a piece.")
    }

    @Test func aMillIsToldToTakeOneOfTheOpponentsPieces() {
        let state = play([.place(2)], from: board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3))
        #expect(state.mustRemove)
        #expect(edition.status(for: .black, in: state, opponent: "Sam") == "Mill. Take one of Sam's pieces.")
        #expect(edition.status(for: .white, in: state, opponent: "Alex") == nil)
        #expect(edition.status(for: .black, in: state, opponent: "Computer") == "Mill. Take one of Computer's pieces.")
        #expect(edition.status(for: .black, in: state) == "Mill. Take one of Your opponent's pieces.")
    }

    @Test func theMillNoticeGoesOnceAPieceIsTaken() {
        let state = play([.place(2), .remove(8)],
                         from: board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3))
        #expect(!state.mustRemove)
        #expect(edition.status(for: .black, in: state, opponent: "Sam") == nil)
        #expect(edition.status(for: .white, in: state, opponent: "Alex") == "Your move.")
    }

    @Test func theWinnerIsToldWhyAndTheLoserNothing() {
        let two = play([.place(2), .remove(21)], from: board(black: [0, 1], white: [20, 21, 22], blackToPlace: 3))
        #expect(edition.rules.outcome(of: two) == .win(.black))
        #expect(edition.status(for: .black, in: two, opponent: "Sam") == "Sam is down to two pieces.")
        #expect(edition.status(for: .white, in: two, opponent: "Alex") == nil)

        let blocked = board(black: [4, 7, 9, 11], white: [0, 1, 2, 3], toMove: .white)
        #expect(edition.rules.outcome(of: blocked) == .win(.black))
        #expect(edition.status(for: .black, in: blocked, opponent: "Sam") == "Sam has no move.")
        #expect(edition.status(for: .white, in: blocked, opponent: "Alex") == nil)
    }

    @Test func aDrawSaysNothingAndGivesItsReason() {
        let state = board(black: [0, 5, 12, 14], white: [20, 21, 22, 23], quiet: 100)
        #expect(edition.rules.outcome(of: state) == .draw)
        #expect(edition.status(for: .black, in: state, opponent: "Sam") == nil)
        #expect(edition.status(for: .white, in: state, opponent: "Alex") == nil)
        #expect(edition.drawReason(in: state) == "Fifty moves each without a mill.")
    }

    @Test func piecesStillToPlaceShowUnderEachName() {
        let start = edition.rules.initialState()
        #expect(edition.detail(for: .black, in: start) == "9 to place")
        #expect(edition.detail(for: .white, in: start) == "9 to place")
        let after = edition.rules.applying(.place(0), to: start)
        #expect(edition.detail(for: .black, in: after) == "8 to place")
        #expect(edition.detail(for: .white, in: after) == "9 to place")
        let last = board(black: [0, 5], white: [20], blackToPlace: 1, whiteToPlace: 1)
        #expect(edition.detail(for: .black, in: last) == "1 to place")
    }

    @Test func onceAllAreDownOnlyThreePiecesAreCalledOut() {
        #expect(edition.detail(for: .black, in: placed) == nil)
        #expect(edition.detail(for: .white, in: placed) == nil)
        let flying = board(black: [0, 5, 12], white: [20, 21, 22, 23])
        #expect(edition.detail(for: .black, in: flying) == "3 pieces")
        #expect(edition.detail(for: .white, in: flying) == nil)
        // Three on the board with more to place is not flying.
        let placing = board(black: [0, 5, 12], white: [20, 21, 22, 23], blackToPlace: 2)
        #expect(edition.detail(for: .black, in: placing) == "2 to place")
    }

    @Test func otherEditionsAreToldTheSameWithOrWithoutTheName() {
        let reversi = ReversiEdition()
        let state = reversi.rules.initialState()
        for side in Side.allCases {
            #expect(reversi.status(for: side, in: state, opponent: "Sam") == reversi.status(for: side, in: state))
        }
    }

    // MARK: - The board's shape

    private let phone = CGSize(width: 343, height: 480)
    private let wide = CGSize(width: 700, height: 500)
    private let small = CGSize(width: 288, height: 288)

    @Test func theBoardIsSquare() {
        #expect(edition.boardRatio == 1)
        for size in [phone, wide, small] {
            let geometry = MorrisGeometry(fitting: size)
            #expect(geometry.size.width == geometry.size.height)
        }
    }

    @Test func theBoardFitsTheSpaceItIsGiven() {
        for size in [phone, wide, small, CGSize(width: 343, height: 200), CGSize(width: 150, height: 600)] {
            let geometry = MorrisGeometry(fitting: size)
            #expect(geometry.size.width <= size.width + 0.001)
            #expect(geometry.size.height <= size.height + 0.001)
            #expect(abs(geometry.side - min(size.width, size.height)) < 0.001)
            let bounds = CGRect(origin: .zero, size: geometry.size).insetBy(dx: -0.001, dy: -0.001)
            #expect(bounds.contains(geometry.grid))
        }
        #expect(MorrisGeometry(fitting: .zero).cell == 0)
    }

    @Test func theOuterSquareIsSixCellsAcrossWithAMarginOfSlate() {
        let geometry = MorrisGeometry(fitting: phone)
        #expect(abs(geometry.grid.width - 6 * geometry.cell) < 0.001)
        #expect(abs(geometry.grid.minX - MorrisGeometry.margin * geometry.cell) < 0.001)
        #expect(abs(geometry.grid.maxX - (geometry.side - MorrisGeometry.margin * geometry.cell)) < 0.001)
        #expect(abs(geometry.center(of: 0).x - geometry.grid.minX) < 0.001)
        #expect(abs(geometry.center(of: 4).x - geometry.grid.maxX) < 0.001)
        #expect(abs(geometry.center(of: 4).y - geometry.grid.maxY) < 0.001)
    }

    @Test func theThreeSquaresNestOneCellApartAndTheMiddlesAlign() {
        let geometry = MorrisGeometry(fitting: phone)
        for place in stride(from: 1, to: 8, by: 2) {
            let outer = geometry.center(of: place)
            let middle = geometry.center(of: 8 + place)
            let inner = geometry.center(of: 16 + place)
            // On a straight line, the middle ring one cell in and the inner ring two.
            let along = hypot(middle.x - outer.x, middle.y - outer.y)
            #expect(abs(along - geometry.cell) < 0.001)
            #expect(abs(hypot(inner.x - outer.x, inner.y - outer.y) - 2 * geometry.cell) < 0.001)
            #expect((outer.x == middle.x && middle.x == inner.x) || (outer.y == middle.y && middle.y == inner.y))
        }
    }

    @Test func everyPointIsAtADifferentPlaceInsideTheBoard() {
        let geometry = MorrisGeometry(fitting: phone)
        var seen = Set<[Int]>()
        for point in 0 ..< 24 {
            let centre = geometry.center(of: point)
            #expect(CGRect(origin: .zero, size: geometry.size).contains(centre))
            #expect(seen.insert([Int(centre.x.rounded()), Int(centre.y.rounded())]).inserted)
        }
    }

    @Test func aPieceAndATargetRingSitInsideTheGapBetweenPoints() {
        let geometry = MorrisGeometry(fitting: phone)
        let piece = geometry.cell * MorrisGeometry.pieceSize
        let dot = geometry.cell * MorrisGeometry.dotSize
        let ring = geometry.cell * MorrisGeometry.targetSize
        #expect(piece < geometry.cell)
        #expect(dot < ring && ring < piece)
        let a = geometry.center(of: 16)
        let b = geometry.center(of: 17)
        #expect(hypot(b.x - a.x, b.y - a.y) > piece)
    }

    @Test func linesAreThreeSquaresAndFourJoins() {
        let geometry = MorrisGeometry(fitting: phone)
        #expect(geometry.lines.count == 12 + 4)
        for line in geometry.lines {
            #expect(line.from.x == line.to.x || line.from.y == line.to.y)
        }
    }

    @Test func everyPointIsBigEnoughToTapOnTheSmallestPhone() {
        // The SE leaves about 288 points of width for the board.
        #expect(MorrisGeometry(fitting: small).cell >= 37)
    }

    // MARK: - Taps

    @Test func aTapAnywhereInAPointsAreaPicksIt() {
        for size in [phone, wide, small] {
            let geometry = MorrisGeometry(fitting: size)
            for point in 0 ..< 24 {
                let area = geometry.tapArea(of: point)
                #expect(geometry.point(at: geometry.center(of: point)) == point)
                #expect(geometry.point(at: CGPoint(x: area.minX + 0.5, y: area.minY + 0.5)) == point)
                #expect(geometry.point(at: CGPoint(x: area.maxX - 0.5, y: area.maxY - 0.5)) == point)
            }
        }
    }

    @Test func tapAreasDoNotOverlap() {
        let geometry = MorrisGeometry(fitting: phone)
        for first in 0 ..< 24 {
            for second in (first + 1) ..< 24 {
                let overlap = geometry.tapArea(of: first).intersection(geometry.tapArea(of: second))
                #expect(overlap.isNull || overlap.width * overlap.height < 0.001)
            }
        }
    }

    @Test func aTapBetweenPointsOrOutsideTheBoardPicksNothing() {
        let geometry = MorrisGeometry(fitting: phone)
        // The middle of the board, where no point is.
        #expect(geometry.point(at: CGPoint(x: geometry.side / 2, y: geometry.side / 2)) == nil)
        #expect(geometry.point(at: CGPoint(x: -10, y: -10)) == nil)
        #expect(geometry.point(at: CGPoint(x: geometry.side + 10, y: 40)) == nil)
        #expect(MorrisGeometry(fitting: .zero).point(at: .zero) == nil)
    }

    @Test func pointsAreNamedByRingAndPlace() {
        #expect(MorrisGeometry.name(of: 0) == "Outer top left")
        #expect(MorrisGeometry.name(of: 3) == "Outer right")
        #expect(MorrisGeometry.name(of: 13) == "Middle bottom")
        #expect(MorrisGeometry.name(of: 22) == "Inner bottom left")
        #expect(Set((0 ..< 24).map { MorrisGeometry.name(of: $0) }).count == 24)
    }

    // MARK: - Following the pieces

    @Test func aPieceThatMovesKeepsItsIdentity() {
        let before = placed
        let tracker = PieceTracker(before)
        let first = tracker.ids(for: before)
        let after = edition.rules.applying(.move(from: 17, to: 18), to: before)
        let next = tracker.ids(for: after)
        #expect(next[18] == first[17])
        #expect(next[17] == nil)
        // Every other piece is unchanged.
        for (point, id) in first where point != 17 { #expect(next[point] == id) }
    }

    @Test func aPieceThatFliesKeepsItsIdentityToo() {
        let before = board(black: [0, 5, 12], white: [20, 21, 22, 23])
        let tracker = PieceTracker(before)
        let first = tracker.ids(for: before)
        let after = edition.rules.applying(.move(from: 0, to: 19), to: before)
        #expect(tracker.ids(for: after)[19] == first[0])
    }

    @Test func aNewPieceIsNewAndATakenPieceIsGone() {
        let start = board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3)
        let tracker = PieceTracker(start)
        let first = tracker.ids(for: start)
        let mill = edition.rules.applying(.place(2), to: start)
        let placedIDs = tracker.ids(for: mill)
        #expect(placedIDs[2] != nil)
        #expect(!first.values.contains(placedIDs[2]!))
        let taken = edition.rules.applying(.remove(8), to: mill)
        let afterTake = tracker.ids(for: taken)
        #expect(afterTake[8] == nil)
        #expect(afterTake[2] == placedIDs[2])
        #expect(afterTake.count == 5)
    }

    @Test func askingAgainForTheSamePositionChangesNothing() {
        let tracker = PieceTracker(placed)
        let once = tracker.ids(for: placed)
        #expect(tracker.ids(for: placed) == once)
    }

    @Test func jumpingToAnotherPositionGivesEveryPieceAnIdentityWithoutClashes() {
        let tracker = PieceTracker(placed)
        _ = tracker.ids(for: placed)
        let elsewhere = board(black: [0, 5, 12, 14], white: [20, 21, 22, 23])
        let ids = tracker.ids(for: elsewhere)
        #expect(ids.count == 8)
        #expect(Set(ids.values).count == 8)
    }

    // MARK: - Played in a session

    private func session(
        _ opponents: Opponents, store: TestLibrary, resume: Rules.State? = nil, blackSeat: Seat = .near,
        think: GameSession<NineMensMorris>.Think? = nil
    ) throws -> GameSession<NineMensMorris> {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "NineMensMorrisEditionTests")!)
        settings.firstMove = .takeTurns
        let snapshot = try resume.map {
            SavedSnapshot(edition: 5, opponents: opponents, blackSeat: blackSeat, isTable: false,
                          state: try JSONEncoder().encode($0), savedAt: Date())
        }
        let session = GameSession(
            edition: 5, rules: NineMensMorris(hardTime: .milliseconds(30)),
            request: LaunchRequest(opponents: opponents, isTable: false, resume: snapshot),
            library: store.library, settings: settings, think: think)
        session.begin()
        return session
    }

    @Test func aPointThatIsTakenCannotBePlacedOn() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        game.play(.place(4))
        let before = game.state
        game.play(.place(4))
        #expect(game.state == before)
    }

    @Test func aMoveThatIsNotLegalIsRefusedAndTheTurnStays() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        let seat = game.seatToMove
        let before = game.state
        // Nothing to slide while pieces are in hand, and nothing to take without a mill.
        game.play(.move(from: 0, to: 1))
        game.play(.remove(3))
        #expect(game.state == before)
        #expect(game.seatToMove == seat)
    }

    @Test func aMillKeepsTheTurnForTheSameSeatUntilAPieceIsTaken() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let start = board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: start)
        #expect(game.seatToMove == .near)
        game.play(.place(2))
        #expect(game.seatToMove == .near)
        // Only a removal is accepted now.
        game.play(.place(5))
        #expect(game.state.black == mask([0, 1, 2]))
        game.play(.remove(0))
        #expect(game.state.white == mask([8, 12, 20]))
        game.play(.remove(8))
        #expect(game.state.white == mask([12, 20]))
        #expect(game.seatToMove == .far)
    }

    @Test func undoAfterTakingAPieceGoesBackToChoosingWhichToTake() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let start = board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: start)
        game.play(.place(2))
        game.play(.remove(8))
        #expect(game.canUndo(.near))
        game.undo()
        // The mill stands and the piece is back, to be taken or not.
        #expect(game.state.mustRemove)
        #expect(game.state.white == mask([8, 12, 20]))
        #expect(game.seatToMove == .near)
        game.play(.remove(12))
        #expect(game.state.white == mask([8, 20]))
    }

    @Test func undoRightAfterTheMillTakesBackThePlacing() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let start = board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: start)
        game.play(.place(2))
        #expect(game.canUndo(.near))
        game.undo()
        #expect(game.state == start)
        #expect(!game.state.mustRemove)
        #expect(game.seatToMove == .near)
    }

    @Test func aGameDownToTwoPiecesEndsAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let start = board(black: [0, 1], white: [20, 21, 22], blackToPlace: 3)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: start)
        game.play(.place(2))
        #expect(game.end == nil)
        game.play(.remove(21))
        #expect(game.end == GameEnd(winner: .near, resigned: false))
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins + rivalry.draws == 1)
        let before = game.state
        game.play(.place(5))
        #expect(game.state == before)
    }

    @Test func aWholeGameEndsAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        var plies = 0
        while game.end == nil && plies < 1500 {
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
        let start = board(black: [0, 5, 12, 14], white: [20, 21, 22, 23], quiet: 99)
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: start)
        game.play(.move(from: 0, to: 1))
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

    @Test func theComputerTakesAPieceAfterItsOwnMill() async throws {
        let store = try TestLibrary()
        let rules = NineMensMorris()
        // The computer is black and makes a mill, then must take a piece on its next turn.
        let start = board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3)
        let think: GameSession<NineMensMorris>.Think = { state, _ in
            rules.legalMoves(in: state).first { if case .place(2) = $0 { true } else { false } }
                ?? rules.legalMoves(in: state).first
        }
        let game = try session(.solo(.easy), store: store, resume: start, blackSeat: .far, think: think)
        while let thinking = game.thinking { await thinking.value }
        // It placed on 2, then went on to take a piece, and now it is your turn.
        #expect(game.state.black & Rules.bit(2) != 0)
        #expect(game.state.white.nonzeroBitCount == 2)
        #expect(!game.state.mustRemove)
        #expect(game.seatToMove == .near)
    }

    @Test func aSavedMillComesBackStillWaitingForAPieceToBeTaken() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let mill = play([.place(2)], from: board(black: [0, 1], white: [8, 12, 20], blackToPlace: 3, whiteToPlace: 3))
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: mill)
        #expect(game.state.mustRemove)
        #expect(game.state.note.mill == mask([0, 1, 2]))
        #expect(edition.status(for: .black, in: game.state, opponent: "Sam") == "Mill. Take one of Sam's pieces.")
        game.play(.remove(12))
        #expect(game.state.white == mask([8, 20]))
    }
}
