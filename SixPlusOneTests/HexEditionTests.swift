import CoreGraphics
import Foundation
import SixPlusOneEngine
import SwiftUI
import Testing
@testable import SixPlusOne

struct HexEditionTests {
    let edition = HexEdition()
    typealias Rules = Hex

    private let phone = CGSize(width: 343, height: 480)
    private let se = CGSize(width: 343, height: 461)
    private let wide = CGSize(width: 700, height: 500)
    private let ipad = CGSize(width: 700, height: 900)

    private func cell(_ row: Int, _ column: Int) -> Int { Rules.cell(row: row, column: column) }

    private func place(_ row: Int, _ column: Int) -> Rules.Move { .place(cell(row, column)) }

    /// x is a black stone, o a white one.
    private func position(_ rows: [String], toMove: Side = .black) -> Rules.State {
        var black = Rules.Cells()
        var white = Rules.Cells()
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                if character == "x" { black = black.inserting(cell(row, column)) }
                if character == "o" { white = white.inserting(cell(row, column)) }
            }
        }
        return Rules.State(black: black, white: white, toMove: toMove)
    }

    private func play(_ moves: [Rules.Move], from start: Rules.State? = nil) -> Rules.State {
        var state = start ?? edition.rules.initialState()
        for move in moves { state = edition.rules.applying(move, to: state) }
        return state
    }

    private let empty = Array(repeating: ".........", count: 9)

    /// Black has the middle column except for (5, 4), and it is black's move.
    private var nearlyWon: Rules.State {
        var rows = empty
        for row in 0 ..< 9 where row != 5 { rows[row] = "....x...." }
        rows[0] = "....x...."
        rows[2] = "o...x...."
        return position(rows)
    }

    /// Black has won, top to bottom.
    private var blackWon: Rules.State { play([place(5, 4)], from: nearlyWon) }

    /// White has won, left to right.
    private var whiteWon: Rules.State {
        var rows = empty
        rows[4] = "ooooooooo"
        rows[1] = "x........"
        return position(rows)
    }

    // MARK: - The edition

    @Test func itIsNumberSevenOnBasalt() {
        #expect(edition.info.number == 7)
        #expect(edition.info.name == "Hex")
        #expect(edition.info.material == .basalt)
        #expect(Catalogue.playable(7)?.info == edition.info)
    }

    @Test func itIsInTheCatalogueAfterDraughts() {
        #expect(Catalogue.built.map(\.info.number) == Array(1 ... 7))
    }

    @Test func theBoardIsAboutRootThreeTimesLongerThanWide() {
        #expect(abs(edition.boardRatio - 3.0.squareRoot()) < 1e-9)
    }

    // MARK: - Words

    @Test func eachSideIsToldWhenItIsTheirMove() {
        let start = edition.rules.initialState()
        #expect(edition.status(for: .black, in: start) == "Your move.")
        #expect(edition.status(for: .white, in: start) == nil)
        let one = play([place(2, 2)])
        #expect(edition.status(for: .white, in: one) == "Your move.")
        #expect(edition.status(for: .black, in: one) == nil)
    }

    @Test func theSideThatLostTheStoneIsToldWhy() {
        let swapped = play([place(2, 6), .swap])
        #expect(edition.status(for: .black, in: swapped, opponent: "Sam") == "Sam took your stone. Your move.")
        #expect(edition.status(for: .white, in: swapped, opponent: "Eva") == nil)
        // Once black has played on, there is nothing more to say.
        let next = play([place(1, 1)], from: swapped)
        #expect(edition.status(for: .white, in: next, opponent: "Eva") == "Your move.")
        #expect(edition.status(for: .black, in: next, opponent: "Sam") == nil)
    }

    @Test func theWinnerIsToldWhichWayTheyJoined() {
        #expect(edition.status(for: .black, in: blackWon) == "Top to bottom.")
        #expect(edition.status(for: .white, in: blackWon) == nil)
        #expect(edition.status(for: .white, in: whiteWon) == "Left to right.")
        #expect(edition.status(for: .black, in: whiteWon) == nil)
    }

    @Test func eachNameShowsWhichWayThatPlayerJoins() {
        let start = edition.rules.initialState()
        #expect(edition.detail(for: .black, in: start) == "Top to bottom")
        #expect(edition.detail(for: .white, in: start) == "Left to right")
        // The result says it instead.
        #expect(edition.detail(for: .black, in: blackWon) == nil)
        #expect(edition.detail(for: .white, in: whiteWon) == nil)
    }

    @Test func aGameIsNeverDrawn() {
        #expect(edition.drawReason(in: edition.rules.initialState()) == nil)
        #expect(edition.status(for: .black, in: blackWon) != nil)
    }

    // MARK: - The offer

    @Test func whiteIsOfferedTheFirstStoneOnce() {
        let start = edition.rules.initialState()
        #expect(edition.offer(for: .black, in: start) == nil)
        #expect(edition.offer(for: .white, in: start) == nil)

        let one = play([place(3, 5)])
        let offer = edition.offer(for: .white, in: one)
        #expect(offer?.title == "Take this stone")
        #expect(offer?.move == .swap)
        #expect(edition.offer(for: .black, in: one) == nil)

        // After white plays on, or takes the stone, it is gone.
        #expect(edition.offer(for: .white, in: play([place(5, 3)], from: one)) == nil)
        #expect(edition.offer(for: .black, in: play([place(5, 3)], from: one)) == nil)
        let swapped = play([.swap], from: one)
        #expect(edition.offer(for: .white, in: swapped) == nil)
        #expect(edition.offer(for: .black, in: swapped) == nil)
    }

    @Test func nothingIsOfferedOnceTheGameIsWon() {
        #expect(edition.offer(for: .white, in: blackWon) == nil)
        #expect(edition.offer(for: .white, in: whiteWon) == nil)
    }

    @Test func otherEditionsOfferNothing() {
        let reversi = ReversiEdition()
        #expect(reversi.offer(for: .black, in: reversi.rules.initialState()) == nil)
        #expect(reversi.offer(for: .white, in: reversi.rules.initialState()) == nil)
    }

    // MARK: - Geometry

    private func inside(_ point: CGPoint, _ polygon: [CGPoint], slack: CGFloat = 0.001) -> Bool {
        // A convex polygon, clockwise on the screen.
        for index in 0 ..< polygon.count {
            let (a, b) = (polygon[index], polygon[(index + 1) % polygon.count])
            let cross = (b.x - a.x) * (point.y - a.y) - (b.y - a.y) * (point.x - a.x)
            if cross < -slack * hypot(b.x - a.x, b.y - a.y) { return false }
        }
        return true
    }

    @Test(arguments: [true, false])
    func theBoardFitsTheSpaceItIsGiven(isVertical: Bool) {
        for space in [phone, se, wide, ipad, CGSize(width: 288, height: 288), CGSize(width: 500, height: 320)] {
            let geometry = HexGeometry(fitting: space, isVertical: isVertical)
            #expect(geometry.size.width <= space.width + 0.001)
            #expect(geometry.size.height <= space.height + 0.001)
            // It is as large as the space allows in one direction.
            let touches = abs(geometry.size.width - space.width) < 0.001 || abs(geometry.size.height - space.height) < 0.001
            #expect(touches)
        }
    }

    @Test(arguments: [true, false])
    func theBoardKeepsItsProportionsInEitherOrientation(isVertical: Bool) {
        let size = HexGeometry(fitting: ipad, isVertical: isVertical).size
        let long = max(size.width, size.height)
        let short = min(size.width, size.height)
        #expect(abs(long / short - HexGeometry.ratio) < 1e-6)
        #expect((size.height > size.width) == isVertical)
    }

    @Test func aBoardFilledToTheShapeTheGameScreenGivesIsTheRightShape() {
        // The game screen sizes the board by the ratio; the geometry then fills it exactly.
        let layout = GameLayout(screen: CGSize(width: 390, height: 844), playersSitAtLongSides: false, isTable: false)
        let size = layout.boardSize(in: CGSize(width: 340, height: 520), ratio: edition.boardRatio)
        let geometry = HexGeometry(fitting: size, isVertical: true)
        #expect(abs(geometry.size.width - size.width) < 0.001)
        #expect(abs(geometry.size.height - size.height) < 0.001)
    }

    @Test func theHexagonsAreBigEnoughToTapOnAnIPhoneSE() {
        // The game screen leaves about this much for the board on the smallest phone.
        let geometry = HexGeometry(fitting: se, isVertical: true)
        #expect(geometry.flats >= 30)
        #expect(HexGeometry(fitting: ipad, isVertical: true).flats > geometry.flats)
    }

    @Test(arguments: [true, false])
    func neighbouringCellsAreExactlyOneHexagonApart(isVertical: Bool) {
        let geometry = HexGeometry(fitting: ipad, isVertical: isVertical)
        for a in 0 ..< Rules.cellCount {
            let neighbours = Set(Rules.neighbours(of: a))
            for b in 0 ..< Rules.cellCount where b != a {
                let (p, q) = (geometry.center(of: a), geometry.center(of: b))
                let distance = hypot(p.x - q.x, p.y - q.y)
                if neighbours.contains(b) {
                    #expect(abs(distance - geometry.flats) < 0.001, "cells \(a) and \(b)")
                } else {
                    #expect(distance > geometry.flats * 1.5, "cells \(a) and \(b)")
                }
            }
        }
    }

    @Test func standingUpWhitesEdgesAreVerticalAndLyingDownBlacksAreHorizontal() {
        let standing = HexGeometry(fitting: ipad, isVertical: true)
        for row in 0 ..< 9 {
            #expect(abs(standing.center(of: cell(row, 0)).x - standing.center(of: cell(0, 0)).x) < 0.001)
            #expect(abs(standing.center(of: cell(row, 8)).x - standing.center(of: cell(0, 8)).x) < 0.001)
        }
        // Black's top edge slopes down to the right.
        #expect(standing.center(of: cell(0, 8)).y > standing.center(of: cell(0, 0)).y)
        // Rows run down the left.
        #expect(standing.center(of: cell(8, 0)).y > standing.center(of: cell(0, 0)).y)

        let lying = HexGeometry(fitting: wide, isVertical: false)
        for column in 0 ..< 9 {
            #expect(abs(lying.center(of: cell(0, column)).y - lying.center(of: cell(0, 0)).y) < 0.001)
            #expect(abs(lying.center(of: cell(8, column)).y - lying.center(of: cell(8, 0)).y) < 0.001)
        }
        // Each row down leans to the right, so white's left edge slopes.
        #expect(lying.center(of: cell(8, 0)).x > lying.center(of: cell(0, 0)).x)
    }

    @Test(arguments: [true, false])
    func everyHexagonIsWhollyOnTheBoard(isVertical: Bool) {
        for space in [phone, wide, ipad] {
            let geometry = HexGeometry(fitting: space, isVertical: isVertical)
            let corners = geometry.corners
            for cell in 0 ..< Rules.cellCount {
                let path = geometry.hexagon(of: cell)
                // Sample the six corners from the path's bounds and centre.
                let bounds = path.boundingRect
                #expect(bounds.minX >= -0.001 && bounds.minY >= -0.001)
                #expect(bounds.maxX <= geometry.size.width + 0.001 && bounds.maxY <= geometry.size.height + 0.001)
                let centre = geometry.center(of: cell)
                for corner in 0 ..< 6 {
                    let angle = HexGeometry.angle(ofCorner: corner, isVertical: isVertical)
                    let vertex = CGPoint(x: centre.x + geometry.radius * cos(angle), y: centre.y + geometry.radius * sin(angle))
                    #expect(inside(vertex, corners))
                }
            }
        }
    }

    @Test func standingUpHexagonsHaveFlatTopsAndLyingDownTheyArePointed() {
        let standing = HexGeometry(fitting: ipad, isVertical: true)
        let flat = standing.hexagon(of: cell(4, 4)).boundingRect
        #expect(abs(flat.width - 2 * standing.radius) < 0.001)
        #expect(abs(flat.height - standing.flats) < 0.001)
        let lying = HexGeometry(fitting: wide, isVertical: false)
        let pointed = lying.hexagon(of: cell(4, 4)).boundingRect
        #expect(abs(pointed.width - lying.flats) < 0.001)
        #expect(abs(pointed.height - 2 * lying.radius) < 0.001)
    }

    @Test(arguments: [true, false])
    func aTapPicksTheCellItIsOver(isVertical: Bool) {
        let geometry = HexGeometry(fitting: ipad, isVertical: isVertical)
        for cell in 0 ..< Rules.cellCount {
            let centre = geometry.center(of: cell)
            #expect(geometry.cell(at: centre) == cell)
            // Just inside each edge of the hexagon, towards a neighbour, is still this cell.
            for other in Rules.neighbours(of: cell) {
                let there = geometry.center(of: other)
                let toward = CGPoint(x: centre.x + (there.x - centre.x) * 0.45, y: centre.y + (there.y - centre.y) * 0.45)
                #expect(geometry.cell(at: toward) == cell)
                let beyond = CGPoint(x: centre.x + (there.x - centre.x) * 0.55, y: centre.y + (there.y - centre.y) * 0.55)
                #expect(geometry.cell(at: beyond) == other)
            }
        }
    }

    @Test func aTapBesideTheCellsPicksNothing() {
        let geometry = HexGeometry(fitting: ipad, isVertical: true)
        for point in [CGPoint(x: 1, y: 1), CGPoint(x: geometry.size.width - 1, y: 1),
                      CGPoint(x: 1, y: geometry.size.height - 1), CGPoint(x: -20, y: 100),
                      CGPoint(x: geometry.size.width + 20, y: 100)] {
            #expect(geometry.cell(at: point) == nil)
        }
        #expect(HexGeometry(fitting: .zero, isVertical: true).cell(at: .zero) == nil)
    }

    @Test(arguments: [true, false])
    func theOutlineIsAParallelogramAroundTheCells(isVertical: Bool) {
        let geometry = HexGeometry(fitting: ipad, isVertical: isVertical)
        let corners = geometry.corners
        #expect(corners.count == 4)
        // Opposite sides are parallel and equal.
        let (a, b, c, d) = (corners[0], corners[1], corners[2], corners[3])
        #expect(abs((b.x - a.x) - (c.x - d.x)) < 0.001 && abs((b.y - a.y) - (c.y - d.y)) < 0.001)
        #expect(abs((d.x - a.x) - (c.x - b.x)) < 0.001 && abs((d.y - a.y) - (c.y - b.y)) < 0.001)
        // It touches all four sides of the board's rectangle.
        let xs = corners.map(\.x), ys = corners.map(\.y)
        #expect(abs(xs.min()!) < 0.001 && abs(ys.min()!) < 0.001)
        #expect(abs(xs.max()! - geometry.size.width) < 0.001 && abs(ys.max()! - geometry.size.height) < 0.001)
        // Every cell centre is inside it.
        for cell in 0 ..< Rules.cellCount { #expect(inside(geometry.center(of: cell), corners)) }
    }

    @Test func theOutlineMovesItsSidesInForABorder() {
        let geometry = HexGeometry(fitting: ipad, isVertical: true)
        let outline = HexOutline(isVertical: true)
        let rect = CGRect(origin: .zero, size: geometry.size)
        let whole = outline.path(in: rect).boundingRect
        let smaller = outline.inset(by: 4).path(in: rect)
        #expect(smaller.boundingRect.width < whole.width)
        #expect(smaller.boundingRect.height < whole.height)
        // Every side has moved in by 4: the corners of the inset polygon sit inside the original.
        let pointsOf = HexOutline.inset(geometry.corners, by: 4)
        for point in pointsOf { #expect(inside(point, geometry.corners, slack: 0.01)) }
        // Moving in by nothing leaves it where it was.
        for (point, corner) in zip(HexOutline.inset(geometry.corners, by: 0), geometry.corners) {
            #expect(abs(point.x - corner.x) < 0.001 && abs(point.y - corner.y) < 0.001)
        }
        // The distance across between the two long sides falls by twice as much.
        func across(_ p: [CGPoint]) -> CGFloat {
            // From the first corner to the line through the last two.
            let (a, b, point) = (p[2], p[3], p[0])
            let length = hypot(b.x - a.x, b.y - a.y)
            return abs((b.x - a.x) * (a.y - point.y) - (a.x - point.x) * (b.y - a.y)) / length
        }
        #expect(abs((across(geometry.corners) - across(pointsOf)) - 8) < 0.01)
    }

    @Test(arguments: [true, false])
    func theEdgeBarsLieBetweenTheCellsAndTheOutline(isVertical: Bool) {
        let geometry = HexGeometry(fitting: ipad, isVertical: isVertical)
        for side in [Side.black, .white] {
            for far in [false, true] {
                let bar = geometry.edge(of: side, far: far)
                #expect(inside(bar.from, geometry.corners) && inside(bar.to, geometry.corners))
                // Clear of every hexagon.
                for cell in 0 ..< Rules.cellCount {
                    let centre = geometry.center(of: cell)
                    let length = hypot(bar.to.x - bar.from.x, bar.to.y - bar.from.y)
                    let across = abs((bar.to.x - bar.from.x) * (bar.from.y - centre.y)
                        - (bar.from.x - centre.x) * (bar.to.y - bar.from.y)) / length
                    #expect(across >= geometry.radius * 1.1, "cell \(cell)")
                }
            }
        }
    }

    @Test func blacksBarsRunAlongBlacksEdgesAndWhitesAlongWhites() {
        let geometry = HexGeometry(fitting: ipad, isVertical: true)
        // Standing up, white's bars are vertical.
        let white = geometry.edge(of: .white, far: false)
        #expect(abs(white.from.x - white.to.x) < 0.001)
        let black = geometry.edge(of: .black, far: false)
        #expect(black.to.y > black.from.y && black.to.x > black.from.x)
        // The two bars of a side are at opposite ends of the board.
        let farWhite = geometry.edge(of: .white, far: true)
        #expect(farWhite.from.x > white.from.x + geometry.size.width / 2)

        let lying = HexGeometry(fitting: wide, isVertical: false)
        let top = lying.edge(of: .black, far: false)
        #expect(abs(top.from.y - top.to.y) < 0.001)
    }

    @Test @MainActor func everyCellHasItsOwnName() {
        let names = (0 ..< Rules.cellCount).map(HexGeometry.name(of:))
        #expect(Set(names).count == 81)
        #expect(names[0] == "Row 1, column 1")
        #expect(names[80] == "Row 9, column 9")
    }

    // MARK: - Played in a session

    private func session(
        _ opponents: Opponents, store: TestLibrary, resume: Rules.State? = nil, blackSeat: Seat = .near,
        think: GameSession<Hex>.Think? = nil
    ) throws -> GameSession<Hex> {
        let settings = AppSettings(defaults: UserDefaults(suiteName: "HexEditionTests")!)
        settings.firstMove = .takeTurns
        let snapshot = try resume.map {
            SavedSnapshot(edition: 7, opponents: opponents, blackSeat: blackSeat, isTable: false,
                          state: try JSONEncoder().encode($0), savedAt: Date())
        }
        let session = GameSession(
            edition: 7, rules: Hex(hardTime: .milliseconds(30)),
            request: LaunchRequest(opponents: opponents, isTable: false, resume: snapshot),
            library: store.library, settings: settings, think: think)
        session.begin()
        return session
    }

    @Test func aStoneGoesOnAnEmptyCellAndOnlyThere() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        game.play(place(4, 4))
        #expect(game.state.stone(at: cell(4, 4)) == .black)
        #expect(game.seatToMove == .far)
        let before = game.state
        game.play(place(4, 4))
        #expect(game.state == before)
        game.play(place(0, 0))
        #expect(game.state.stone(at: cell(0, 0)) == .white)
        #expect(game.seatToMove == .near)
    }

    @Test func theSwapIsRefusedUnlessItIsOffered() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        game.play(.swap)
        #expect(game.state == edition.rules.initialState())
        game.play(place(2, 2))
        game.play(place(6, 6))
        let before = game.state
        game.play(.swap)
        #expect(game.state == before)
    }

    @Test func takingTheStoneTurnsItWhiteMirrorsItAndHandsTheMoveToBlack() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        game.play(place(2, 6))
        #expect(game.seatToMove == .far)
        game.play(.swap)
        #expect(game.state.black.count == 0)
        #expect(game.state.white.cells == [cell(6, 2)])
        #expect(game.seatToMove == .near)
        #expect(game.end == nil)
        // It is not offered again, and black plays on.
        game.play(.swap)
        #expect(game.state.white.cells == [cell(6, 2)])
        game.play(place(4, 4))
        #expect(game.state.stone(at: cell(4, 4)) == .black)
        #expect(game.seatToMove == .far)
    }

    @Test func aSwapCanBeTakenBack() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        game.play(place(3, 3))
        let offered = game.state
        game.play(.swap)
        #expect(game.canUndo(.far))
        game.undo()
        #expect(game.state == offered)
        #expect(Rules.offersSwap(in: game.state))
        #expect(game.seatToMove == .far)
    }

    @Test func aSavedGameComesBackWithTheStoneStillOffered() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let offered = play([place(3, 3)])
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: offered)
        #expect(game.seatToMove == .far)
        #expect(edition.offer(for: .white, in: game.state)?.move == .swap)
        game.play(.swap)
        #expect(game.state.white.cells == [cell(3, 3)])
    }

    @Test func joiningTheEdgesEndsTheGameAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store, resume: nearlyWon)
        game.play(place(5, 4))
        #expect(game.end == GameEnd(winner: .near, resigned: false))
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins + rivalry.draws == 1)
        // Nothing more can be played.
        let before = game.state
        game.play(place(0, 0))
        #expect(game.state == before)
        #expect(Rules.winningChain(in: game.state).count == 9)
    }

    @Test func aWholeGameEndsWithAWinnerAndIsLoggedOnce() throws {
        let store = try TestLibrary()
        let players = try store.players("Eva", "Sam")
        let game = try session(.pair(near: players[0], far: players[1]), store: store)
        var plies = 0
        while game.end == nil && plies < 100 {
            let moves = game.rules.legalMoves(in: game.state)
            #expect(!moves.isEmpty)
            // Never take the stone, so that the whole board fills if it must.
            game.play(moves.first { $0 != .swap }!)
            plies += 1
        }
        #expect(game.end?.winner != nil)
        #expect(plies <= 81)
        let rivalry = store.library.rivalry(players[0], players[1])
        #expect(rivalry.firstWins + rivalry.secondWins + rivalry.draws == 1)
        #expect(rivalry.draws == 0)
    }

    @Test(arguments: Level.allCases)
    func theComputerAnswersWithALegalMove(level: Level) async throws {
        let store = try TestLibrary()
        let game = try session(.solo(level), store: store)
        if game.isComputerTurn { await game.thinking?.value }
        let before = game.state
        game.play(place(1, 1))
        let afterYou = game.state
        if game.isComputerTurn { await game.thinking?.value }
        #expect(game.state != afterYou || !game.isComputerTurn)
        #expect(game.state != before)
        let overlap = Set(game.state.black.cells).intersection(game.state.white.cells)
        #expect(overlap.isEmpty)
    }

    @Test func theComputerTakesAStrongFirstStoneAndTheStatusSaysSo() async throws {
        let store = try TestLibrary()
        let game = try session(.solo(.medium), store: store)
        if game.isComputerTurn { await game.thinking?.value }
        game.play(place(4, 4))
        while let thinking = game.thinking { await thinking.value }
        #expect(Rules.wasSwapped(game.state))
        #expect(game.state.white.cells == [cell(4, 4)])
        #expect(game.seatToMove == .near)
        #expect(edition.status(for: .black, in: game.state, opponent: "Computer") == "Computer took your stone. Your move.")
    }

    @Test func theComputerPlaysTheStoneThatWinsAtEveryLevel() async throws {
        for level in Level.allCases {
            let store = try TestLibrary()
            // The computer is black, one stone from joining top and bottom.
            let game = try session(.solo(level), store: store, resume: nearlyWon, blackSeat: .far)
            while let thinking = game.thinking { await thinking.value }
            #expect(game.end == GameEnd(winner: .far, resigned: false))
        }
    }
}
