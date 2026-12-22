import Foundation
import Testing
@testable import SixPlusOneEngine

struct NineMensMorrisTests {
    typealias Rules = NineMensMorris
    let rules = NineMensMorris(hardTime: .milliseconds(30))

    private struct Grid: Equatable { let column: Int; let row: Int }

    private func at(_ point: Int) -> Grid { Grid(column: Rules.column(of: point), row: Rules.row(of: point)) }

    private func bit(_ points: Int...) -> UInt32 { points.reduce(0) { $0 | Rules.bit($1) } }

    private func mask(_ points: [Int]) -> UInt32 { points.reduce(0) { $0 | Rules.bit($1) } }

    /// A position drawn row by row from the top, on a 7 by 7 grid: X is black, O is white,
    /// . is an empty point. Anything else, such as a space, is off the board.
    private func position(
        _ rows: [String], toMove: Side = .black,
        blackToPlace: Int = 0, whiteToPlace: Int = 0,
        mustRemove: Bool = false, quiet: Int = 0
    ) -> Rules.State {
        precondition(rows.count == 7 && rows.allSatisfy { $0.count == 7 })
        var black: UInt32 = 0
        var white: UInt32 = 0
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() {
                guard let point = Rules.point(column: column, row: row) else { continue }
                if character == "X" { black |= Rules.bit(point) }
                if character == "O" { white |= Rules.bit(point) }
            }
        }
        return Rules.State(black: black, white: white, blackToPlace: blackToPlace, whiteToPlace: whiteToPlace,
                           toMove: toMove, mustRemove: mustRemove, quiet: quiet)
    }

    /// Sets pieces on points directly.
    private func board(
        black: [Int], white: [Int], toMove: Side = .black,
        blackToPlace: Int = 0, whiteToPlace: Int = 0, mustRemove: Bool = false, quiet: Int = 0
    ) -> Rules.State {
        Rules.State(black: mask(black), white: mask(white), blackToPlace: blackToPlace,
                    whiteToPlace: whiteToPlace, toMove: toMove, mustRemove: mustRemove, quiet: quiet)
    }

    private func play(_ moves: [Rules.Move], from start: Rules.State? = nil) -> Rules.State {
        var current = start ?? rules.initialState()
        for move in moves {
            #expect(rules.legalMoves(in: current).contains(move), "\(move) should be legal")
            current = rules.applying(move, to: current)
        }
        return current
    }

    // Eighteen placements that make no mill. Black takes the corners and the middle ring's
    // sides, white the outer sides and the rest, leaving 18 to 23 empty.
    private let blackPlacings = [0, 2, 4, 6, 9, 11, 13, 15, 17]
    private let whitePlacings = [1, 3, 5, 7, 8, 10, 12, 14, 16]

    private var placed: Rules.State {
        var moves: [Rules.Move] = []
        for index in 0 ..< 9 {
            moves.append(.place(blackPlacings[index]))
            moves.append(.place(whitePlacings[index]))
        }
        return play(moves)
    }

    // MARK: - The board

    @Test func thereAre24PointsOnASevenBySevenGrid() {
        var seen = Set<[Int]>()
        for point in 0 ..< 24 {
            let column = Rules.column(of: point)
            let row = Rules.row(of: point)
            #expect((0 ... 6).contains(column) && (0 ... 6).contains(row))
            #expect(seen.insert([column, row]).inserted)
            #expect(Rules.point(column: column, row: row) == point)
        }
        #expect(seen.count == 24)
        #expect(Rules.point(column: 3, row: 3) == nil)
        #expect(Rules.point(column: 1, row: 0) == nil)
    }

    @Test func theThreeSquaresSitOneInsideTheOther() {
        // Outer corners, then the middle ring and the inner ring.
        #expect(at(0) == Grid(column: 0, row: 0))
        #expect(at(4) == Grid(column: 6, row: 6))
        #expect(at(8) == Grid(column: 1, row: 1))
        #expect(at(12) == Grid(column: 5, row: 5))
        #expect(at(16) == Grid(column: 2, row: 2))
        #expect(at(20) == Grid(column: 4, row: 4))
        #expect(at(7) == Grid(column: 0, row: 3))
        #expect(at(3) == Grid(column: 6, row: 3))
    }

    @Test func linesAreSymmetricAndThereAre32OfThem() {
        var lines = 0
        for point in 0 ..< 24 {
            for other in Rules.points(in: Rules.neighbours[point]) {
                #expect(Rules.neighbours[other] & Rules.bit(point) != 0)
                lines += 1
            }
        }
        #expect(lines == 64)
    }

    @Test func cornersJoinTwoPointsAndTheMiddleRingsSidesJoinFour() {
        for point in 0 ..< 24 {
            let count = Rules.neighbours[point].nonzeroBitCount
            let isSide = point % 2 == 1
            if !isSide {
                #expect(count == 2)
            } else if point / 8 == 1 {
                #expect(count == 4)
            } else {
                #expect(count == 3)
            }
        }
    }

    @Test func neighboursAreOneStepAlongALineOnTheGrid() {
        for point in 0 ..< 24 {
            for other in Rules.points(in: Rules.neighbours[point]) {
                let sameRow = Rules.row(of: point) == Rules.row(of: other)
                let sameColumn = Rules.column(of: point) == Rules.column(of: other)
                #expect(sameRow != sameColumn)
                // Nothing lies between them.
                let columns = min(Rules.column(of: point), Rules.column(of: other)) ... max(Rules.column(of: point), Rules.column(of: other))
                let rows = min(Rules.row(of: point), Rules.row(of: other)) ... max(Rules.row(of: point), Rules.row(of: other))
                for column in columns {
                    for row in rows {
                        if let between = Rules.point(column: column, row: row) {
                            #expect(between == point || between == other)
                        }
                    }
                }
            }
        }
    }

    @Test func thereAreSixteenMillsEachOnThreePointsOfAStraightLine() {
        #expect(Rules.mills.count == 16)
        #expect(Set(Rules.mills).count == 16)
        for mill in Rules.mills {
            let points = Rules.points(in: mill)
            #expect(points.count == 3)
            let columns = Set(points.map { Rules.column(of: $0) })
            let rows = Set(points.map { Rules.row(of: $0) })
            #expect(columns.count == 1 || rows.count == 1)
        }
    }

    @Test func everyPointIsOnExactlyTwoMills() {
        for point in 0 ..< 24 {
            #expect(Rules.mills.filter { $0 & Rules.bit(point) != 0 }.count == 2)
        }
    }

    // MARK: - The start and placing

    @Test func startsEmptyWithNinePiecesEachInHandAndBlackToMove() {
        let state = rules.initialState()
        #expect(state.black == 0 && state.white == 0)
        #expect(state.blackToPlace == 9 && state.whiteToPlace == 9)
        #expect(rules.sideToMove(in: state) == .black)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(Rules.phase(of: state) == .placing)
        #expect(!state.mustRemove)
    }

    @Test func aPieceMayBePlacedOnAnyEmptyPoint() {
        let state = rules.initialState()
        #expect(Set(rules.legalMoves(in: state)) == Set((0 ..< 24).map { Rules.Move.place($0) }))
        #expect(rules.legalMoves(in: state).count == 24)
    }

    @Test func placingUsesAPieceFromYourHandAndPassesTheTurn() {
        let next = rules.applying(.place(4), to: rules.initialState())
        #expect(next.black == bit(4))
        #expect(next.blackToPlace == 8 && next.whiteToPlace == 9)
        #expect(rules.sideToMove(in: next) == .white)
        #expect(next.note.to == 4 && next.note.from == nil)
    }

    @Test func aPointThatIsTakenCannotBePlacedOn() {
        let next = rules.applying(.place(4), to: rules.initialState())
        let moves = rules.legalMoves(in: next)
        #expect(!moves.contains(.place(4)))
        #expect(moves.count == 23)
    }

    @Test func eighteenPlacingsPutAllThePiecesDownAndMovingBegins() {
        let state = placed
        #expect(state.blackToPlace == 0 && state.whiteToPlace == 0)
        #expect(state.black.nonzeroBitCount == 9 && state.white.nonzeroBitCount == 9)
        #expect(rules.sideToMove(in: state) == .black)
        #expect(Rules.phase(of: state) == .sliding)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(state.quiet == 0)
        for move in rules.legalMoves(in: state) {
            if case .place = move { Issue.record("no placing once all are down") }
        }
    }

    @Test func eachSideHoldsItsOwnPiecesInHandUntilItHasPlacedThem() {
        var state = rules.initialState()
        for index in 0 ..< 4 {
            state = rules.applying(.place(blackPlacings[index]), to: state)
            state = rules.applying(.place(whitePlacings[index]), to: state)
        }
        #expect(state.blackToPlace == 5 && state.whiteToPlace == 5)
        #expect(Rules.phase(of: state) == .placing)
    }

    // MARK: - Moving

    @Test func aPieceSlidesOnlyToAnEmptyNeighbour() {
        let state = placed
        let moves = rules.legalMoves(in: state)
        for move in moves {
            guard case .move(let from, let to) = move else { Issue.record("only moves now"); continue }
            #expect(state.black & Rules.bit(from) != 0)
            #expect(state.emptyPoints & Rules.bit(to) != 0)
            #expect(Rules.neighbours[from] & Rules.bit(to) != 0)
        }
        // Only the pieces beside the six empty points on the inner ring can move.
        #expect(Set(moves) == [.move(from: 17, to: 18), .move(from: 11, to: 19),
                               .move(from: 13, to: 21), .move(from: 15, to: 23)])
    }

    @Test func aMovedPieceLeavesItsOldPointAndTheTurnPasses() {
        let state = rules.applying(.move(from: 17, to: 18), to: placed)
        #expect(state.black & Rules.bit(17) == 0)
        #expect(state.black & Rules.bit(18) != 0)
        #expect(rules.sideToMove(in: state) == .white)
        #expect(state.note.from == 17 && state.note.to == 18)
        #expect(state.quiet == 1)
    }

    @Test func aPieceCannotJumpOverOthersOrOffTheLines() {
        let state = placed
        let moves = rules.legalMoves(in: state)
        #expect(!moves.contains(.move(from: 15, to: 19)))
        #expect(!moves.contains(.move(from: 0, to: 18)))
    }

    @Test func slidingAcrossTheJoinsBetweenRingsWorksOnlyAtTheMiddlesOfSides() {
        let state = self.board(black: [1, 0, 4, 13], white: [22, 20, 18, 14])
        let moves = rules.legalMoves(in: state)
        // 1 joins 9 and 13 joins 5 and 21, but the corner 0 joins nothing on another ring.
        #expect(moves.contains(.move(from: 1, to: 9)))
        #expect(!moves.contains(.move(from: 0, to: 8)))
        #expect(moves.contains(.move(from: 13, to: 12)))
        #expect(moves.contains(.move(from: 13, to: 5)))
        #expect(moves.contains(.move(from: 13, to: 21)))
        #expect(!moves.contains(.move(from: 13, to: 14)))
        #expect(!moves.contains(.move(from: 13, to: 4)))
    }

    // MARK: - Flying

    @Test func withThreePiecesAndNoneInHandAPieceMayFlyToAnyEmptyPoint() {
        let state = self.board(black: [0, 5, 12], white: [20, 21, 22, 23])
        #expect(Rules.phase(of: state) == .flying)
        let moves = rules.legalMoves(in: state)
        #expect(moves.count == 3 * 17)
        #expect(moves.contains(.move(from: 0, to: 19)))
        #expect(moves.contains(.move(from: 5, to: 1)))
        for move in moves {
            guard case .move(_, let to) = move else { Issue.record("only moves"); continue }
            #expect(state.emptyPoints & Rules.bit(to) != 0)
        }
    }

    @Test func withFourPiecesAPieceCannotFly() {
        let state = self.board(black: [0, 5, 12, 14], white: [20, 21, 22, 23])
        #expect(Rules.phase(of: state) == .sliding)
        #expect(!rules.legalMoves(in: state).contains(.move(from: 0, to: 19)))
    }

    @Test func threePiecesWithSomeStillInHandMeansPlacingNotFlying() {
        let state = self.board(black: [0, 5], white: [20, 21, 22, 23], blackToPlace: 1)
        #expect(Rules.phase(of: state) == .placing)
        #expect(rules.legalMoves(in: state).allSatisfy { if case .place = $0 { true } else { false } })
    }

    @Test func eachSideFliesOnlyOnceItIsDownToThree() {
        // White has four and slides; black has three and flies.
        let state = self.board(black: [0, 5, 12], white: [20, 21, 22, 23], toMove: .white)
        #expect(Rules.phase(of: state) == .sliding)
        #expect(Rules.destinations(from: 21, in: state) == bit(13))
        var blackToMove = state
        blackToMove.toMove = .black
        #expect(Rules.destinations(from: 0, in: blackToMove) == blackToMove.emptyPoints)
    }

    @Test func destinationsShowWhereAPieceMayGo() {
        let sliding = board(black: [0, 5, 12, 14], white: [20, 21, 22, 23])
        #expect(Rules.destinations(from: 0, in: sliding) == bit(1, 7))
        #expect(Rules.destinations(from: 12, in: sliding) == bit(11, 13))
        // Not for the other side's pieces, or an empty point.
        #expect(Rules.destinations(from: 20, in: sliding) == 0)
        #expect(Rules.destinations(from: 9, in: sliding) == 0)

        let flying = board(black: [0, 5, 12], white: [20, 21, 22, 23])
        #expect(Rules.destinations(from: 0, in: flying) == flying.emptyPoints)
    }

    // MARK: - Mills and taking pieces

    @Test func threeInALineIsAMillAndLetsTheSameSideTakeAPiece() {
        let state = board(black: [0, 1], white: [20, 21, 22], blackToPlace: 3, whiteToPlace: 4)
        let next = rules.applying(.place(2), to: state)
        #expect(next.mustRemove)
        #expect(rules.sideToMove(in: next) == .black)
        #expect(Rules.phase(of: next) == .removing)
        #expect(next.note.mill == bit(0, 1, 2))
        #expect(rules.outcome(of: next) == .ongoing)
        #expect(Set(rules.legalMoves(in: next)) == [.remove(20), .remove(21), .remove(22)])
    }

    @Test func takingAPieceRemovesItAndPassesTheTurn() {
        let state = board(black: [0, 1], white: [20, 21, 22], blackToPlace: 3, whiteToPlace: 4)
        let next = rules.applying(.remove(21), to: rules.applying(.place(2), to: state))
        #expect(next.white == bit(20, 22))
        #expect(next.black == bit(0, 1, 2))
        #expect(!next.mustRemove)
        #expect(rules.sideToMove(in: next) == .white)
        #expect(next.note.removed == 21)
        #expect(next.note.mill == 0)
        // The piece that made the mill is still marked.
        #expect(next.note.to == 2)
    }

    @Test func aMillMadeBySlidingTakesAPieceToo() {
        // Black slides 9 to 1 to complete the top side.
        let state = board(black: [0, 2, 9, 12], white: [19, 20, 21, 22])
        let next = rules.applying(.move(from: 9, to: 1), to: state)
        #expect(next.mustRemove)
        #expect(next.note.mill == bit(0, 1, 2))
        #expect(next.note.from == 9)
    }

    @Test func aMillMadeByFlyingTakesAPieceToo() {
        let state = board(black: [0, 1, 12], white: [19, 20, 21, 22])
        let next = rules.applying(.move(from: 12, to: 2), to: state)
        #expect(next.mustRemove)
        #expect(next.note.mill == bit(0, 1, 2))
    }

    @Test func aMillAcrossTheRingsCounts() {
        let state = board(black: [1, 9, 12, 13], white: [19, 20, 21, 22], blackToPlace: 1)
        let next = rules.applying(.place(17), to: state)
        #expect(next.mustRemove)
        #expect(next.note.mill == bit(1, 9, 17))
    }

    @Test func aMillMadeByTheOtherSidesMoveIsNotCounted() {
        // Black already holds a mill; white's move does not give black another removal.
        let state = board(black: [0, 1, 2, 12], white: [19, 20, 22, 13], toMove: .white)
        let next = rules.applying(.move(from: 19, to: 18), to: state)
        #expect(!next.mustRemove)
        #expect(rules.sideToMove(in: next) == .black)
    }

    @Test func movingOutOfAMillAndBackMakesANewOne() {
        var state = self.board(black: [0, 1, 2, 12], white: [19, 20, 22, 14])
        state = rules.applying(.move(from: 1, to: 9), to: state)
        #expect(!state.mustRemove)
        state = rules.applying(.move(from: 14, to: 13), to: state)
        state = rules.applying(.move(from: 9, to: 1), to: state)
        #expect(state.mustRemove)
        #expect(state.note.mill == bit(0, 1, 2))
    }

    @Test func makingTwoMillsWithOneMoveTakesOnlyOnePiece() {
        // Placing on 0 completes both the top side and the left side.
        let state = board(black: [1, 2, 6, 7, 12], white: [19, 21, 13, 10, 16], blackToPlace: 1, whiteToPlace: 1)
        let next = rules.applying(.place(0), to: state)
        #expect(next.mustRemove)
        #expect(next.note.mill == bit(0, 1, 2, 6, 7))
        let moves = rules.legalMoves(in: next)
        #expect(moves.count == 5)
        let after = rules.applying(.remove(19), to: next)
        #expect(!after.mustRemove)
        #expect(after.white.nonzeroBitCount == 4)
        #expect(rules.sideToMove(in: after) == .white)
    }

    @Test func aPieceInAMillMayNotBeTakenWhileOthersAreNot() {
        // White's 16, 17 and 18 are a mill; 21 stands alone.
        let state = board(black: [0, 1, 2], white: [16, 17, 18, 21], toMove: .black, mustRemove: true)
        #expect(Set(rules.legalMoves(in: state)) == [.remove(21)])
        #expect(Rules.removable(in: state) == bit(21))
    }

    @Test func everyPieceMayBeTakenWhenAllAreInMills() {
        let state = board(black: [0, 1, 2], white: [16, 17, 18, 8, 9, 10], toMove: .black, mustRemove: true)
        #expect(Rules.removable(in: state) == bit(16, 17, 18, 8, 9, 10))
        #expect(Set(rules.legalMoves(in: state)) == Set([16, 17, 18, 8, 9, 10].map { Rules.Move.remove($0) }))
    }

    @Test func aPieceSharedByTwoMillsIsProtectedWhileEitherStands() {
        // 16, 17 and 18 are a mill; 22 and 5 stand alone.
        let state = board(black: [0, 1, 2], white: [16, 17, 18, 22, 5], toMove: .black, mustRemove: true)
        #expect(Rules.removable(in: state) == bit(22, 5))
    }

    @Test func youCannotTakeYourOwnPieces() {
        let state = board(black: [0, 1, 2, 5], white: [20, 21, 22, 12], toMove: .black, mustRemove: true)
        for move in rules.legalMoves(in: state) {
            guard case .remove(let point) = move else { Issue.record("only removals"); continue }
            #expect(state.white & Rules.bit(point) != 0)
        }
    }

    @Test func piecesTakenDuringPlacingDoNotComeBackToTheHand() {
        let start = board(black: [0, 1], white: [20, 21, 22], blackToPlace: 5, whiteToPlace: 4)
        let after = play([.place(2), .remove(21)], from: start)
        #expect(after.whiteToPlace == 4)
        #expect(after.total(of: .white) == 6)
        #expect(after.total(of: .black) == 7)
    }

    @Test func aMillResetsTheDrawCountAndSlidingAddsToIt() {
        var state = self.board(black: [0, 2, 9, 12], white: [19, 20, 21, 22], quiet: 30)
        state = rules.applying(.move(from: 12, to: 13), to: state)
        #expect(state.quiet == 31)
        state = rules.applying(.move(from: 22, to: 23), to: state)
        #expect(state.quiet == 32)
        state = rules.applying(.move(from: 9, to: 1), to: state)
        #expect(state.mustRemove)
        #expect(state.quiet == 0)
    }

    @Test func placingDoesNotCountTowardsTheDraw() {
        let state = placed
        #expect(state.quiet == 0)
    }

    // MARK: - Winning

    @Test func downToTwoPiecesLosesTheGame() {
        let before = board(black: [0, 1], white: [20, 21, 22], blackToPlace: 3)
        let mill = rules.applying(.place(2), to: before)
        #expect(rules.outcome(of: mill) == .ongoing)
        let after = rules.applying(.remove(21), to: mill)
        #expect(rules.outcome(of: after) == .win(.black))
        #expect(rules.legalMoves(in: after).isEmpty)
    }

    @Test func piecesStillInHandCountTowardsNotBeingDownToTwo() {
        // White has two on the board but three in hand.
        let state = board(black: [0, 1, 2, 5], white: [20, 21], toMove: .white, blackToPlace: 0, whiteToPlace: 3)
        #expect(rules.outcome(of: state) == .ongoing)
        // With one in hand it is three, and one more taken ends it.
        let three = self.board(black: [0, 1], white: [20, 21], blackToPlace: 2, whiteToPlace: 1)
        let mill = rules.applying(.place(2), to: three)
        let after = rules.applying(.remove(20), to: mill)
        #expect(rules.outcome(of: after) == .win(.black))
    }

    @Test func aSideThatCannotMoveLoses() {
        // White's four pieces on 0 to 3 are hemmed in by black on 7, 9, 4 and 11.
        let state = board(black: [4, 7, 9, 11], white: [0, 1, 2, 3], toMove: .white)
        #expect(rules.outcome(of: state) == .win(.black))
        #expect(rules.legalMoves(in: state).isEmpty)
    }

    @Test func theSameBoardIsPlayOnWhenTheBlockedSideIsNotToMove() {
        let state = board(black: [4, 7, 9, 11], white: [0, 1, 2, 3], toMove: .black)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(!rules.legalMoves(in: state).isEmpty)
    }

    @Test func aSideWithThreePiecesIsNeverBlockedBecauseItFlies() {
        let state = board(black: [7, 9, 11], white: [0, 1, 2], toMove: .white)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(!rules.legalMoves(in: state).isEmpty)
    }

    @Test func aSideWithPiecesInHandIsNeverBlocked() {
        let state = board(black: [4, 7, 9, 11], white: [0, 1, 2, 3], toMove: .white, whiteToPlace: 2)
        #expect(rules.outcome(of: state) == .ongoing)
        #expect(!rules.legalMoves(in: state).isEmpty)
    }

    @Test func takingTheLastFreePieceBlocksTheRest() {
        // After black takes white's 20, white's other four have nowhere to go.
        let state = board(black: [4, 7, 9, 11], white: [0, 1, 2, 3, 20], toMove: .black, mustRemove: true)
        let after = rules.applying(.remove(20), to: state)
        #expect(rules.outcome(of: after) == .win(.black))
    }

    @Test func aBlockedWinTakesPlaceOnTheSideThatIsToMoveEvenWithAMillCount() {
        // A win by blocking comes before the draw count is looked at.
        let state = board(black: [4, 7, 9, 11], white: [0, 1, 2, 3], toMove: .white, quiet: 100)
        #expect(rules.outcome(of: state) == .win(.black))
    }

    // MARK: - Drawing

    @Test func fiftyMovesEachWithoutAMillIsADraw() {
        let ongoing = board(black: [0, 5, 12, 14], white: [20, 21, 22, 23], quiet: 99)
        #expect(rules.outcome(of: ongoing) == .ongoing)
        let drawn = rules.applying(.move(from: 0, to: 1), to: ongoing)
        #expect(drawn.quiet == 100)
        #expect(rules.outcome(of: drawn) == .draw)
        #expect(rules.legalMoves(in: drawn).isEmpty)
    }

    @Test func aMillOnTheLastMoveStartsTheCountAgain() {
        let state = board(black: [0, 2, 9, 12], white: [19, 20, 21, 22], quiet: 99)
        let after = rules.applying(.move(from: 9, to: 1), to: state)
        #expect(after.quiet == 0)
        #expect(rules.outcome(of: after) == .ongoing)
    }

    @Test func theCountOnlyRunsOnceTheMovingBegins() {
        // 18 placings, and the count has not moved.
        #expect(placed.quiet == 0)
        let after = rules.applying(.move(from: 17, to: 18), to: placed)
        #expect(after.quiet == 1)
    }

    // MARK: - A position is its pieces, not how it was reached

    @Test func theNoteTakesNoPartInEquality() {
        let first = board(black: [0, 5], white: [1, 2], blackToPlace: 4, whiteToPlace: 4)
        var second = first
        second.note = Rules.Note(to: 5, from: 4, removed: 3, mill: 7)
        #expect(first == second)
        #expect(first.hashValue == second.hashValue)
    }

    @Test func sideToMoveAndHandsAreWhatMakeApositionDifferent() {
        let base = board(black: [0, 5], white: [1, 2], blackToPlace: 4, whiteToPlace: 4)
        var other = base
        other.toMove = .white
        #expect(base != other)
        other = base
        other.blackToPlace = 3
        #expect(base != other)
        other = base
        other.mustRemove = true
        #expect(base != other)
    }

    @Test func theDrawCountOnlyMattersOnceItIsNearTheLimit() {
        let base = board(black: [0, 5, 12, 14], white: [20, 21, 22, 23])
        var other = base
        other.quiet = 40
        #expect(base == other)
        #expect(base.hashValue == other.hashValue)
        other.quiet = 79
        #expect(base == other)
        other.quiet = 80
        #expect(base != other)
        var later = base
        later.quiet = 90
        #expect(other != later)
    }

    @Test func aPositionSurvivesSavingAndLoadingWithItsNote() throws {
        var state = placed
        state = rules.applying(.move(from: 17, to: 18), to: state)
        state.quiet = 85
        let data = try JSONEncoder().encode(state)
        let loaded = try JSONDecoder().decode(Rules.State.self, from: data)
        #expect(loaded == state)
        #expect(loaded.note == state.note)
        #expect(loaded.quiet == 85)
        #expect(rules.legalMoves(in: loaded) == rules.legalMoves(in: state))

        let mill = rules.applying(.place(2), to: self.board(black: [0, 1], white: [20, 21, 22], blackToPlace: 3))
        let again = try JSONDecoder().decode(Rules.State.self, from: JSONEncoder().encode(mill))
        #expect(again.mustRemove)
        #expect(again.note.mill == bit(0, 1, 2))
    }

    @Test func movesSurviveSavingAndLoading() throws {
        for move in [Rules.Move.place(3), .move(from: 4, to: 5), .remove(7)] {
            let loaded = try JSONDecoder().decode(Rules.Move.self, from: JSONEncoder().encode(move))
            #expect(loaded == move)
        }
    }

    // MARK: - Whole games

    private func randomGame(seed: UInt64) -> (state: Rules.State, plies: Int) {
        var generator = SeededGenerator(seed: seed)
        var state = rules.initialState()
        var plies = 0
        while rules.outcome(of: state) == .ongoing && plies < 1500 {
            let moves = rules.legalMoves(in: state)
            #expect(!moves.isEmpty)
            let before = state
            state = rules.applying(moves[generator.index(below: moves.count)], to: state)
            // Pieces are only ever lost, and never more than nine of each.
            for side in Side.allCases {
                #expect(state.total(of: side) <= before.total(of: side))
                #expect(state.total(of: side) <= 9)
                #expect(state.toPlace(of: side) >= 0)
            }
            #expect(state.black & state.white == 0)
            #expect((state.black | state.white) & ~Rules.allPoints == 0)
            plies += 1
        }
        return (state, plies)
    }

    @Test func randomGamesAlwaysStayLegalAndEnd() {
        var blackWon = false
        var whiteWon = false
        for seed in 1 ... 150 as ClosedRange<UInt64> {
            let game = randomGame(seed: seed)
            #expect(game.plies < 1500)
            #expect(rules.outcome(of: game.state) != .ongoing)
            #expect(rules.legalMoves(in: game.state).isEmpty)
            blackWon = blackWon || rules.outcome(of: game.state) == .win(.black)
            whiteWon = whiteWon || rules.outcome(of: game.state) == .win(.white)
        }
        // Random play reaches wins for both sides.
        #expect(blackWon && whiteWon)
    }

    @Test func legalMovesComeInTheSameOrderEveryTime() {
        let states = [rules.initialState(), placed, board(black: [0, 5, 12], white: [20, 21, 22, 23])]
        for state in states {
            #expect(rules.legalMoves(in: state) == rules.legalMoves(in: state))
        }
    }

    @Test func everyLegalMoveIsDistinct() {
        let state = placed
        let moves = rules.legalMoves(in: state)
        #expect(Set(moves).count == moves.count)
        let flying = self.board(black: [0, 5, 12], white: [20, 21, 22, 23])
        #expect(Set(rules.legalMoves(in: flying)).count == rules.legalMoves(in: flying).count)
    }

    // MARK: - Evaluation

    @Test func theEvaluationIsTheNegationForTheOtherSide() {
        var generator = SeededGenerator(seed: 17)
        var state = rules.initialState()
        while rules.outcome(of: state) == .ongoing {
            #expect(rules.evaluate(state, for: .black) == -rules.evaluate(state, for: .white))
            let moves = rules.legalMoves(in: state)
            state = rules.applying(moves[generator.index(below: moves.count)], to: state)
        }
        #expect(rules.evaluate(rules.initialState(), for: .black) == 0)
    }

    @Test func morePiecesIsBetter() {
        let level = board(black: [0, 5, 12], white: [20, 22, 14], blackToPlace: 2, whiteToPlace: 2)
        let extra = board(black: [0, 5, 12], white: [20, 22, 14], blackToPlace: 3, whiteToPlace: 2)
        #expect(rules.evaluate(extra, for: .black) > rules.evaluate(level, for: .black))
        #expect(rules.evaluate(extra, for: .white) < rules.evaluate(level, for: .white))
    }

    @Test func aCompleteMillAndATwoInALineAreWorthHaving() {
        let loose = board(black: [0, 4, 12], white: [20, 22, 14], blackToPlace: 3, whiteToPlace: 3)
        let pair = board(black: [0, 1, 12], white: [20, 22, 14], blackToPlace: 3, whiteToPlace: 3)
        let mill = board(black: [0, 1, 2], white: [20, 22, 14], blackToPlace: 3, whiteToPlace: 3)
        #expect(rules.evaluate(pair, for: .black) > rules.evaluate(loose, for: .black))
        #expect(rules.evaluate(mill, for: .black) > rules.evaluate(pair, for: .black))
    }

    @Test func aBlockedPositionIsWorseThanAFreeOne() {
        let free = board(black: [4, 7, 9, 12], white: [0, 1, 2, 3], toMove: .black)
        let hemmed = board(black: [4, 7, 9, 11], white: [0, 1, 2, 3], toMove: .black)
        // Black's own room to move, with white's trapped, counts in black's favour.
        #expect(rules.evaluate(hemmed, for: .black) > rules.evaluate(free, for: .black))
    }

    @Test func aMillJustMadeIsWorthAPieceToTheSideThatMadeIt() {
        let waiting = board(black: [0, 1, 2], white: [20, 22, 14, 5], toMove: .black, mustRemove: true)
        var notYet = waiting
        notYet.mustRemove = false
        #expect(rules.evaluate(waiting, for: .black) > rules.evaluate(notYet, for: .black))
        #expect(rules.evaluate(waiting, for: .white) < rules.evaluate(notYet, for: .white))
    }

    @Test func wellConnectedPointsAreWorthMoreThanCorners() {
        let middle = board(black: [9], white: [], blackToPlace: 8, whiteToPlace: 9)
        let corner = board(black: [0], white: [], blackToPlace: 8, whiteToPlace: 9)
        #expect(rules.evaluate(middle, for: .black) > rules.evaluate(corner, for: .black))
    }

    // MARK: - The computer

    private func move(_ state: Rules.State, level: Level, seed: UInt64 = 1, game: Rules? = nil) throws -> SearchResult<Rules.Move> {
        let game = game ?? rules
        let settings = game.settings(for: level)
        let result = try AlphaBetaSearch(game: game).run(
            state, limits: settings.limits, chance: settings.chance, margin: settings.margin, seed: seed)
        return try #require(result)
    }

    /// Black must take a piece. Taking white's 20 leaves white's other four hemmed in, which wins;
    /// taking the other loose piece, 3, does not.
    private var winningRemoval: Rules.State {
        board(black: [4, 7, 9, 11], white: [0, 1, 2, 3, 20], toMove: .black, mustRemove: true)
    }

    @Test(arguments: Level.allCases)
    func everyLevelTakesThePieceThatWinsTheGame(level: Level) throws {
        let state = winningRemoval
        #expect(Set(rules.legalMoves(in: state)) == [.remove(3), .remove(20)])
        for seed in 1 ... 20 as ClosedRange<UInt64> {
            #expect(try move(state, level: level, seed: seed).move == .remove(20))
        }
    }

    /// Black places on 2 to make a mill, takes a piece and leaves white with two.
    private var winningMill: Rules.State {
        board(black: [0, 1, 12], white: [19, 21, 22], blackToPlace: 5, whiteToPlace: 0)
    }

    @Test(arguments: [Level.medium, .hard])
    func theStrongerLevelsMakeTheMillThatWins(level: Level) throws {
        let state = winningMill
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            #expect(try move(state, level: level, seed: seed).move == .place(2))
        }
    }

    /// White has two in a line on the inner right side. Black must place on 20.
    private var blockNeeded: Rules.State {
        board(black: [0, 5, 9], white: [18, 19], blackToPlace: 6, whiteToPlace: 7)
    }

    @Test(arguments: [Level.medium, .hard])
    func theStrongerLevelsBlockAMillThatIsAboutToBeMade(level: Level) throws {
        for seed in 1 ... 10 as ClosedRange<UInt64> {
            #expect(try move(blockNeeded, level: level, seed: seed).move == .place(20))
        }
    }

    @Test func hardMakesAMillWhenItIsOffered() throws {
        let state = board(black: [0, 1, 12, 14], white: [19, 21, 22, 23], blackToPlace: 3, whiteToPlace: 3)
        // Either mill will do: 2 completes the top side and 13 the middle ring's bottom.
        guard case .place(let point) = try move(state, level: .hard).move else {
            Issue.record("it should place a piece")
            return
        }
        #expect(Rules.millsCompleted(at: point, with: state.black | Rules.bit(point)) != 0)
    }

    @Test(arguments: Level.allCases)
    func theComputerOnlyEverPlaysLegalMoves(level: Level) throws {
        for seed in 1 ... 1 as ClosedRange<UInt64> {
            var state = rules.initialState()
            var turn: UInt64 = 0
            while rules.outcome(of: state) == .ongoing {
                let result = try move(state, level: level, seed: seed &* 100 &+ turn)
                #expect(rules.legalMoves(in: state).contains(result.move))
                state = rules.applying(result.move, to: state)
                turn += 1
            }
        }
    }

    @Test(arguments: Level.allCases)
    func theComputerGoesOnToTakeAPieceAfterItsMill(level: Level) throws {
        let mill = rules.applying(.place(2), to: board(black: [0, 1, 12], white: [19, 20, 21, 22], blackToPlace: 3, whiteToPlace: 3))
        #expect(rules.sideToMove(in: mill) == .black)
        let reply = try move(mill, level: level)
        guard case .remove(let point) = reply.move else {
            Issue.record("it should take a piece")
            return
        }
        #expect(mill.white & Rules.bit(point) != 0)
    }

    private func game(black: Level, white: Level, seed: UInt64) throws -> Outcome {
        var state = rules.initialState()
        var turn: UInt64 = 0
        while rules.outcome(of: state) == .ongoing {
            let level = rules.sideToMove(in: state) == .black ? black : white
            state = rules.applying(try move(state, level: level, seed: seed &* 1000 &+ turn).move, to: state)
            turn += 1
        }
        return rules.outcome(of: state)
    }

    private func tally(_ strong: Level, against weak: Level, seeds: ClosedRange<UInt64>) throws -> (strong: Int, weak: Int, drawn: Int) {
        var result = (strong: 0, weak: 0, drawn: 0)
        for seed in seeds {
            for strongIsBlack in [true, false] {
                let outcome = try game(black: strongIsBlack ? strong : weak,
                                       white: strongIsBlack ? weak : strong, seed: seed)
                switch outcome {
                case .win(let side): if (side == .black) == strongIsBlack { result.strong += 1 } else { result.weak += 1 }
                default: result.drawn += 1
                }
            }
        }
        return result
    }

    @Test func hardBeatsEasyOverManySeededGames() throws {
        // Measured: 8 to 0 over four seeds, as both colours.
        let result = try tally(.hard, against: .easy, seeds: 1 ... 5)
        #expect(result.strong >= 8)
        #expect(result.weak <= 1)
    }

    @Test func mediumBeatsEasyMostOfTheTime() throws {
        let result = try tally(.medium, against: .easy, seeds: 1 ... 5)
        #expect(result.strong >= 8)
        #expect(result.strong > result.weak * 3)
    }

    @Test func aSeededGameRepeatsExactly() throws {
        #expect(try game(black: .easy, white: .medium, seed: 7) == game(black: .easy, white: .medium, seed: 7))
        let first = try move(rules.initialState(), level: .easy, seed: 5)
        #expect(try move(rules.initialState(), level: .easy, seed: 5).move == first.move)
    }

    @Test func hardAnswersWithinTwoSeconds() throws {
        let real = NineMensMorris()
        #expect(real.settings(for: .hard).limits.time! <= .seconds(2))
        let clock = ContinuousClock()
        var middle = real.initialState()
        for _ in 0 ..< 10 { middle = real.applying(real.legalMoves(in: middle)[0], to: middle) }
        let flying = board(black: [0, 5, 12], white: [20, 21, 22, 23, 14])
        for state in [real.initialState(), middle, placed, flying] {
            let took = try clock.measure {
                let settings = real.settings(for: .hard)
                _ = try AlphaBetaSearch(game: real).run(state, limits: settings.limits, seed: 1)
            }
            #expect(took < .seconds(2.2))
        }
    }
}
