import Foundation

/// No.5 Nine Men's Morris: three squares, one inside the other, joined at the middle of
/// each side, making 24 points. Black moves first.
///
/// Points are numbered ring by ring, from the outside in, and round each ring clockwise
/// from its top left corner: 0 is the outer top left, 1 the outer top middle, 2 the outer
/// top right, 3 the outer right middle, and so on to 7. The middle ring is 8 to 15 and the
/// inner ring 16 to 23. Each side is a bitmask of them.
///
/// Taking a piece is a move of its own: making a mill leaves the same side to move, and
/// its only moves are the pieces it may take. Nothing here assumes that sides alternate.
public struct NineMensMorris: Game {
    public static let pointCount = 24
    public static let piecesEach = 9
    /// Moves, both sides together, without a mill before the game is drawn: fifty each.
    public static let drawAfter = 100

    public enum Move: Hashable, Codable, Sendable {
        /// Put a piece from your hand on an empty point.
        case place(Int)
        /// Slide a piece along a line, or fly it when you have three.
        case move(from: Int, to: Int)
        /// Take one of the other side's pieces, after a mill.
        case remove(Int)
    }

    /// What the last turn did, for showing it. It takes no part in what a position is.
    public struct Note: Hashable, Codable, Sendable {
        /// Where a piece was placed or moved to.
        public var to: Int?
        /// Where a moved piece came from.
        public var from: Int?
        /// The point a piece was taken from.
        public var removed: Int?
        /// The points of the mill or mills just made, until the piece is taken.
        public var mill: UInt32

        public init(to: Int? = nil, from: Int? = nil, removed: Int? = nil, mill: UInt32 = 0) {
            self.to = to
            self.from = from
            self.removed = removed
            self.mill = mill
        }

        public static let none = Note()
    }

    public enum Phase: Hashable, Sendable {
        /// Putting pieces down.
        case placing
        /// Sliding a piece to a neighbouring point.
        case sliding
        /// Down to three pieces, so any piece may go to any empty point.
        case flying
        /// A mill has just been made and a piece must be taken.
        case removing
    }

    public struct State: Hashable, Codable, Sendable {
        public var black: UInt32
        public var white: UInt32
        public var blackToPlace: Int
        public var whiteToPlace: Int
        public var toMove: Side
        /// The side to move has made a mill and must take a piece.
        public var mustRemove: Bool
        /// Moves, both sides together, since the last mill.
        public var quiet: Int
        public var note: Note

        public init(
            black: UInt32, white: UInt32,
            blackToPlace: Int = 0, whiteToPlace: Int = 0,
            toMove: Side, mustRemove: Bool = false, quiet: Int = 0, note: Note = .none
        ) {
            self.black = black
            self.white = white
            self.blackToPlace = blackToPlace
            self.whiteToPlace = whiteToPlace
            self.toMove = toMove
            self.mustRemove = mustRemove
            self.quiet = quiet
            self.note = note
        }

        /// How far the draw rule has got. Far from it, the count cannot change a result
        /// within any search, so positions that differ only in it are the same position.
        private var quietKey: Int { quiet >= 80 ? quiet : 0 }

        public static func == (lhs: State, rhs: State) -> Bool {
            lhs.black == rhs.black && lhs.white == rhs.white
                && lhs.blackToPlace == rhs.blackToPlace && lhs.whiteToPlace == rhs.whiteToPlace
                && lhs.toMove == rhs.toMove && lhs.mustRemove == rhs.mustRemove
                && lhs.quietKey == rhs.quietKey
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(black)
            hasher.combine(white)
            hasher.combine(blackToPlace)
            hasher.combine(whiteToPlace)
            hasher.combine(toMove)
            hasher.combine(mustRemove)
            hasher.combine(quietKey)
        }

        public func pieces(of side: Side) -> UInt32 { side == .black ? black : white }

        public func toPlace(of side: Side) -> Int { side == .black ? blackToPlace : whiteToPlace }

        /// On the board and still in hand.
        public func total(of side: Side) -> Int { pieces(of: side).nonzeroBitCount + toPlace(of: side) }

        public var emptyPoints: UInt32 { ~(black | white) & NineMensMorris.allPoints }

        public func piece(at point: Int) -> Side? {
            let bit = NineMensMorris.bit(point)
            return black & bit != 0 ? .black : white & bit != 0 ? .white : nil
        }

        /// Down to three pieces with none left to place.
        public func canFly(_ side: Side) -> Bool {
            toPlace(of: side) == 0 && pieces(of: side).nonzeroBitCount == 3
        }
    }

    public let hardTime: Duration

    public init(hardTime: Duration = .milliseconds(1800)) {
        self.hardTime = hardTime
    }

    // MARK: - The board

    public static let allPoints: UInt32 = 0xFF_FFFF

    @inline(__always) public static func bit(_ point: Int) -> UInt32 { 1 << UInt32(point) }

    /// The points in a mask, in order.
    public static func points(in mask: UInt32) -> [Int] {
        var result: [Int] = []
        var rest = mask
        while rest != 0 {
            result.append(rest.trailingZeroBitCount)
            rest &= rest - 1
        }
        return result
    }

    /// Where each point sits on a 7 by 7 grid, with the outer square along its edges.
    private static let coordinates: [(column: Int, row: Int)] = (0 ..< pointCount).map { point in
        let ring = point / 8
        let low = ring, middle = 3, high = 6 - ring
        switch point % 8 {
        case 0: return (low, low)
        case 1: return (middle, low)
        case 2: return (high, low)
        case 3: return (high, middle)
        case 4: return (high, high)
        case 5: return (middle, high)
        case 6: return (low, high)
        default: return (low, middle)
        }
    }

    public static func column(of point: Int) -> Int { coordinates[point].column }
    public static func row(of point: Int) -> Int { coordinates[point].row }

    /// The point at a place on the 7 by 7 grid, if there is one.
    public static func point(column: Int, row: Int) -> Int? {
        coordinates.firstIndex { $0.column == column && $0.row == row }
    }

    /// The points a piece can slide to.
    public static let neighbours: [UInt32] = (0 ..< pointCount).map { point in
        let ring = point / 8
        let place = point % 8
        var mask = bit(ring * 8 + (place + 1) % 8) | bit(ring * 8 + (place + 7) % 8)
        if place % 2 == 1 {
            if ring > 0 { mask |= bit(point - 8) }
            if ring < 2 { mask |= bit(point + 8) }
        }
        return mask
    }

    /// The sixteen lines of three: four sides of each square and four joins between them.
    public static let mills: [UInt32] = {
        var lines: [UInt32] = []
        for ring in 0 ..< 3 {
            for side in 0 ..< 4 {
                let first = ring * 8 + side * 2
                lines.append(bit(first) | bit(first + 1) | bit(ring * 8 + (side * 2 + 2) % 8))
            }
        }
        for place in stride(from: 1, to: 8, by: 2) {
            lines.append(bit(place) | bit(8 + place) | bit(16 + place))
        }
        return lines
    }()

    /// The two lines each point is on.
    private static let millsThrough: [[UInt32]] = (0 ..< pointCount).map { point in
        mills.filter { $0 & bit(point) != 0 }
    }

    /// The pieces of `pieces` that stand in a complete mill.
    public static func piecesInMills(_ pieces: UInt32) -> UInt32 {
        var inside: UInt32 = 0
        for mill in mills where mill & pieces == mill { inside |= mill }
        return inside
    }

    /// The mills a piece standing on `point` completes with `pieces`, as a mask. Zero if none.
    public static func millsCompleted(at point: Int, with pieces: UInt32) -> UInt32 {
        var formed: UInt32 = 0
        for mill in millsThrough[point] where mill & pieces == mill { formed |= mill }
        return formed
    }

    // MARK: - Rules

    public func initialState() -> State {
        State(black: 0, white: 0, blackToPlace: Self.piecesEach, whiteToPlace: Self.piecesEach, toMove: .black)
    }

    public func sideToMove(in state: State) -> Side { state.toMove }

    public static func phase(of state: State) -> Phase {
        if state.mustRemove { return .removing }
        if state.toPlace(of: state.toMove) > 0 { return .placing }
        return state.canFly(state.toMove) ? .flying : .sliding
    }

    /// The pieces the side to move may take after a mill: any that is not in a mill, or
    /// any at all if every one is.
    public static func removable(in state: State) -> UInt32 {
        let pieces = state.pieces(of: state.toMove.opponent)
        let loose = pieces & ~piecesInMills(pieces)
        return loose != 0 ? loose : pieces
    }

    /// Where the piece on `point` may go, for the side to move.
    public static func destinations(from point: Int, in state: State) -> UInt32 {
        let side = state.toMove
        guard !state.mustRemove, state.pieces(of: side) & bit(point) != 0,
              state.toPlace(of: side) == 0 else { return 0 }
        return state.canFly(side) ? state.emptyPoints : neighbours[point] & state.emptyPoints
    }

    private static func hasNoMove(_ state: State) -> Bool {
        let side = state.toMove
        guard state.toPlace(of: side) == 0, !state.canFly(side) else { return false }
        let empty = state.emptyPoints
        var rest = state.pieces(of: side)
        while rest != 0 {
            if neighbours[rest.trailingZeroBitCount] & empty != 0 { return false }
            rest &= rest - 1
        }
        return true
    }

    public func outcome(of state: State) -> Outcome {
        if state.total(of: .black) < 3 { return .win(.white) }
        if state.total(of: .white) < 3 { return .win(.black) }
        if state.mustRemove { return .ongoing }
        if Self.hasNoMove(state) { return .win(state.toMove.opponent) }
        return state.quiet >= Self.drawAfter ? .draw : .ongoing
    }

    public func legalMoves(in state: State) -> [Move] {
        guard outcome(of: state) == .ongoing else { return [] }
        let side = state.toMove
        let own = state.pieces(of: side)
        let other = state.pieces(of: side.opponent)

        if state.mustRemove {
            let targets = Self.points(in: Self.removable(in: state))
            return Self.sorted(targets.map { (Move.remove($0), Self.removeScore($0, own: own, other: other)) })
        }

        let empty = state.emptyPoints
        if state.toPlace(of: side) > 0 {
            return Self.sorted(Self.points(in: empty).map {
                (Move.place($0), Self.landingScore($0, own: own, other: other))
            })
        }

        let flying = state.canFly(side)
        var scored: [(Move, Int)] = []
        for from in Self.points(in: own) {
            let remaining = own & ~Self.bit(from)
            let reach = flying ? empty : Self.neighbours[from] & empty
            for to in Self.points(in: reach) {
                scored.append((.move(from: from, to: to), Self.landingScore(to, own: remaining, other: other)))
            }
        }
        return Self.sorted(scored)
    }

    public func applying(_ move: Move, to state: State) -> State {
        var next = state
        let side = state.toMove
        var formed: UInt32 = 0

        switch move {
        case .place(let point):
            if side == .black {
                next.black |= Self.bit(point)
                next.blackToPlace -= 1
            } else {
                next.white |= Self.bit(point)
                next.whiteToPlace -= 1
            }
            next.note = Note(to: point)
            formed = Self.millsCompleted(at: point, with: next.pieces(of: side))

        case .move(let from, let to):
            let change = Self.bit(from) | Self.bit(to)
            if side == .black { next.black ^= change } else { next.white ^= change }
            next.note = Note(to: to, from: from)
            next.quiet += 1
            formed = Self.millsCompleted(at: to, with: next.pieces(of: side))

        case .remove(let point):
            if side == .black { next.white &= ~Self.bit(point) } else { next.black &= ~Self.bit(point) }
            next.note.removed = point
            next.note.mill = 0
            next.mustRemove = false
            next.toMove = side.opponent
            return next
        }

        if formed != 0 {
            next.quiet = 0
            next.note.mill = formed
            if next.pieces(of: side.opponent) != 0 {
                next.mustRemove = true
                return next
            }
        }
        next.toMove = side.opponent
        return next
    }

    // MARK: - Move order

    /// Best first, and the same order every time.
    private static func sorted(_ moves: [(Move, Int)]) -> [Move] {
        moves.enumerated()
            .sorted { $0.element.1 != $1.element.1 ? $0.element.1 > $1.element.1 : $0.offset < $1.offset }
            .map { $0.element.0 }
    }

    /// How well a piece lands on an empty point: a mill first, then stopping the other
    /// side's, then building towards one, then holding a well-connected point.
    private static func landingScore(_ point: Int, own: UInt32, other: UInt32) -> Int {
        var score = neighbours[point].nonzeroBitCount * 10
        for mill in millsThrough[point] {
            let mine = (mill & own).nonzeroBitCount
            let theirs = (mill & other).nonzeroBitCount
            if theirs == 0 && mine == 2 {
                score += 1000
            } else if mine == 0 && theirs == 2 {
                score += 500
            } else if theirs == 0 && mine == 1 {
                score += 30
            }
        }
        return score
    }

    /// Pieces that are about to make a mill, or that are well connected, are worth taking.
    private static func removeScore(_ point: Int, own: UInt32, other: UInt32) -> Int {
        var score = neighbours[point].nonzeroBitCount * 10
        for mill in millsThrough[point] {
            let mine = (mill & own).nonzeroBitCount
            let theirs = (mill & other).nonzeroBitCount
            if mine == 0 && theirs == 2 {
                score += 400
            } else if mine == 0 && theirs == 1 {
                score += 20
            }
        }
        return score
    }

    // MARK: - Evaluation

    /// How well connected each point is: corners 2, most others 3, the middle ring's 4.
    private static let connections: [Int] = neighbours.map { $0.nonzeroBitCount }

    public func evaluate(_ state: State, for side: Side) -> Int {
        let black = state.black
        let white = state.white
        var score = 100 * (state.total(of: .black) - state.total(of: .white))

        for point in Self.points(in: black) { score += 4 * Self.connections[point] }
        for point in Self.points(in: white) { score -= 4 * Self.connections[point] }

        for mill in Self.mills {
            let mine = (mill & black).nonzeroBitCount
            let theirs = (mill & white).nonzeroBitCount
            if mine == 3 {
                score += 25
            } else if theirs == 3 {
                score -= 25
            } else if mine == 2 && theirs == 0 {
                // Two in a line with the third point empty.
                score += 14
            } else if theirs == 2 && mine == 0 {
                score -= 14
            }
        }

        // Once the pieces are down, a side that cannot move is lost, so room to move counts.
        if state.blackToPlace == 0 && state.whiteToPlace == 0 {
            score += 5 * (Self.mobility(of: .black, in: state) - Self.mobility(of: .white, in: state))
        }

        // A mill just made is a piece about to be taken.
        if state.mustRemove { score += state.toMove == .black ? 90 : -90 }
        return side == .black ? score : -score
    }

    private static func mobility(of side: Side, in state: State) -> Int {
        if state.canFly(side) { return 30 }
        let empty = state.emptyPoints
        var count = 0
        var rest = state.pieces(of: side)
        while rest != 0 {
            count += (neighbours[rest.trailingZeroBitCount] & empty).nonzeroBitCount
            rest &= rest - 1
        }
        return count
    }

    // MARK: - Levels

    public func settings(for level: Level) -> LevelSettings {
        switch level {
        case .easy:
            // Sees little further than its own move, and often plays a worse one.
            LevelSettings(limits: SearchLimits(depth: 1, time: .milliseconds(300)), chance: 0.5, margin: 150)
        case .medium:
            LevelSettings(limits: SearchLimits(depth: 5, time: .milliseconds(1000)), chance: 0.08, margin: 30)
        case .hard:
            LevelSettings(limits: SearchLimits(time: hardTime))
        }
    }
}
