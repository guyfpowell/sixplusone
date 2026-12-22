import Foundation

/// No.4 Reversi: 8 by 8, black moves first. A move is the square a disc is placed on.
///
/// Squares are numbered along the rows from the top left, 0 to 63, and each side is a
/// bitboard of them. A player with no legal move is passed: `applying` leaves the same
/// side to move, so nothing here assumes that sides alternate.
public struct Reversi: Game {
    public static let size = 8
    public static let squareCount = size * size

    public typealias Move = Int

    /// What the last move did, for showing it. It takes no part in what a position is.
    public struct Note: Hashable, Codable, Sendable {
        /// Where the disc was placed.
        public var placed: Int?
        /// The squares whose discs it turned, as a bitboard.
        public var turned: UInt64
        /// The side that had no move and was passed over.
        public var passed: Side?

        public init(placed: Int? = nil, turned: UInt64 = 0, passed: Side? = nil) {
            self.placed = placed
            self.turned = turned
            self.passed = passed
        }

        public static let none = Note()
    }

    public struct State: Hashable, Codable, Sendable {
        public var black: UInt64
        public var white: UInt64
        public var toMove: Side
        public var note: Note

        /// A position. If `toMove` has no move but the other side has, the other side is to move.
        public init(black: UInt64, white: UInt64, toMove: Side, note: Note = .none) {
            self.black = black
            self.white = white
            self.note = note
            let own = toMove == .black ? black : white
            let other = toMove == .black ? white : black
            if Reversi.moveMask(own, other) == 0 && Reversi.moveMask(other, own) != 0 {
                self.toMove = toMove.opponent
            } else {
                self.toMove = toMove
            }
        }

        /// A position that is already known to have its side to move right.
        init(black: UInt64, white: UInt64, toMove: Side, note: Note, unchecked: Void) {
            self.black = black
            self.white = white
            self.toMove = toMove
            self.note = note
        }

        public static func == (lhs: State, rhs: State) -> Bool {
            lhs.black == rhs.black && lhs.white == rhs.white && lhs.toMove == rhs.toMove
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(black)
            hasher.combine(white)
            hasher.combine(toMove)
        }

        public func discs(of side: Side) -> UInt64 { side == .black ? black : white }

        /// How many discs `side` has on the board.
        public func count(of side: Side) -> Int { discs(of: side).nonzeroBitCount }

        public var emptySquares: UInt64 { ~(black | white) }

        public func disc(at square: Int) -> Side? {
            let bit = Reversi.bit(square)
            return black & bit != 0 ? .black : white & bit != 0 ? .white : nil
        }

        /// Whether the last move turned the disc on `square`.
        public func wasTurned(_ square: Int) -> Bool { note.turned & Reversi.bit(square) != 0 }
    }

    /// How long Hard may think. The computer never keeps a player waiting longer than two seconds.
    public var hardTime: Duration

    public init(hardTime: Duration = .milliseconds(1800)) {
        self.hardTime = hardTime
    }

    // MARK: - Squares

    public static func square(row: Int, column: Int) -> Int { row * size + column }
    public static func row(of square: Int) -> Int { square / size }
    public static func column(of square: Int) -> Int { square % size }
    public static func bit(_ square: Int) -> UInt64 { 1 << UInt64(square) }

    /// The squares in a bitboard, in ascending order.
    public static func squares(in board: UInt64) -> [Int] {
        var rest = board
        var result: [Int] = []
        while rest != 0 {
            result.append(rest.trailingZeroBitCount)
            rest &= rest - 1
        }
        return result
    }

    // MARK: - Rules

    public func initialState() -> State {
        // The centre four, crossed: white on the main diagonal.
        State(black: Self.bit(28) | Self.bit(35), white: Self.bit(27) | Self.bit(36), toMove: .black)
    }

    public func sideToMove(in state: State) -> Side { state.toMove }

    public func legalMoves(in state: State) -> [Int] {
        let mask = Self.moves(in: state)
        return mask == 0 ? [] : Self.order.filter { mask & Self.bit($0) != 0 }
    }

    /// The squares the side to move may play, as a bitboard. Empty once the game is over.
    public static func moves(in state: State) -> UInt64 {
        state.toMove == .black ? moveMask(state.black, state.white) : moveMask(state.white, state.black)
    }

    public func applying(_ move: Int, to state: State) -> State {
        let mover = state.toMove
        let own = state.discs(of: mover)
        let other = state.discs(of: mover.opponent)
        let placed = Self.bit(move)
        let flips = Self.flipMask(placed, own, other)
        let newOwn = own | placed | flips
        let newOther = other & ~flips

        var note = Note(placed: move, turned: flips)
        var toMove = mover.opponent
        if Self.moveMask(newOther, newOwn) == 0 && Self.moveMask(newOwn, newOther) != 0 {
            // The other side is passed over.
            toMove = mover
            note.passed = mover.opponent
        }
        return State(black: mover == .black ? newOwn : newOther,
                     white: mover == .black ? newOther : newOwn,
                     toMove: toMove, note: note, unchecked: ())
    }

    public func outcome(of state: State) -> Outcome {
        if Self.moves(in: state) != 0 { return .ongoing }
        let black = state.count(of: .black)
        let white = state.count(of: .white)
        return black == white ? .draw : .win(black > white ? .black : .white)
    }

    // MARK: - Bitboards

    private static let notFirstColumn: UInt64 = 0xFEFE_FEFE_FEFE_FEFE
    private static let notLastColumn: UInt64 = 0x7F7F_7F7F_7F7F_7F7F

    /// Every disc moved one step the way `direction` says, without wrapping round the edges.
    @inline(__always)
    private static func shifted(_ board: UInt64, _ direction: Int) -> UInt64 {
        switch direction {
        case 0: (board << 1) & notFirstColumn
        case 1: (board >> 1) & notLastColumn
        case 2: board << 8
        case 3: board >> 8
        case 4: (board << 9) & notFirstColumn
        case 5: (board << 7) & notLastColumn
        case 6: (board >> 7) & notFirstColumn
        default: (board >> 9) & notLastColumn
        }
    }

    /// Where `own` may place a disc to trap some of `other`.
    static func moveMask(_ own: UInt64, _ other: UInt64) -> UInt64 {
        let empty = ~(own | other)
        var moves: UInt64 = 0
        for direction in 0 ..< 8 {
            var trapped = shifted(own, direction) & other
            // A line can hold six discs between the two ends.
            for _ in 0 ..< 5 { trapped |= shifted(trapped, direction) & other }
            moves |= shifted(trapped, direction) & empty
        }
        return moves
    }

    /// The discs a disc placed on `placed` turns.
    static func flipMask(_ placed: UInt64, _ own: UInt64, _ other: UInt64) -> UInt64 {
        var flips: UInt64 = 0
        for direction in 0 ..< 8 {
            var line: UInt64 = 0
            var next = shifted(placed, direction)
            while next & other != 0 {
                line |= next
                next = shifted(next, direction)
            }
            if next & own != 0 { flips |= line }
        }
        return flips
    }

    /// The discs `move` would turn, as a bitboard, for the side to move.
    public func turns(_ move: Int, in state: State) -> UInt64 {
        Self.flipMask(Self.bit(move), state.discs(of: state.toMove), state.discs(of: state.toMove.opponent))
    }

    // MARK: - Move order

    /// How much each square is worth to hold, used to try the likeliest moves first.
    private static let weights: [Int] = {
        let rows = [
            [100, -20, 10, 5],
            [-20, -50, -2, -2],
            [10, -2, -1, -1],
            [5, -2, -1, -1],
        ]
        return (0 ..< 64).map { square in
            let row = min(square / 8, 7 - square / 8)
            let column = min(square % 8, 7 - square % 8)
            return rows[row][column]
        }
    }()

    /// Corners first, then edges and the middle, and the squares beside empty corners last.
    private static let order: [Int] = (0 ..< 64).sorted {
        weights[$0] != weights[$1] ? weights[$0] > weights[$1] : $0 < $1
    }

    // MARK: - Evaluation

    private static let corners: UInt64 = 0x8100_0000_0000_0081
    /// The squares along each edge between the corner and its neighbours.
    private static let edges: UInt64 = 0x3C00_0000_0000_003C | 0x0000_0101_0101_0000 | 0x0000_8080_8080_0000

    /// Each corner, the square diagonal to it and the two beside it.
    private static let cornerGroups: [(corner: UInt64, diagonal: UInt64, beside: UInt64)] = [
        (bit(0), bit(9), bit(1) | bit(8)),
        (bit(7), bit(14), bit(6) | bit(15)),
        (bit(56), bit(49), bit(48) | bit(57)),
        (bit(63), bit(54), bit(55) | bit(62)),
    ]

    public func evaluate(_ state: State, for side: Side) -> Int {
        let black = state.black
        let white = state.white
        let taken = black | white
        var score = 0

        score += 100 * (Self.corners & black).nonzeroBitCount - 100 * (Self.corners & white).nonzeroBitCount
        score += 10 * (Self.edges & black).nonzeroBitCount - 10 * (Self.edges & white).nonzeroBitCount

        // A disc beside a corner that is still empty gives the corner away.
        for group in Self.cornerGroups where taken & group.corner == 0 {
            score -= 45 * (group.diagonal & black).nonzeroBitCount - 45 * (group.diagonal & white).nonzeroBitCount
            score -= 15 * (group.beside & black).nonzeroBitCount - 15 * (group.beside & white).nonzeroBitCount
        }

        // The more places a side can play, the less it can be hemmed in.
        score += 7 * (Self.moveMask(black, white).nonzeroBitCount - Self.moveMask(white, black).nonzeroBitCount)

        // Late on, discs are what counts.
        let played = taken.nonzeroBitCount
        if played > 44 {
            score += (played - 44) * 3 * (black.nonzeroBitCount - white.nonzeroBitCount)
        }
        return side == .black ? score : -score
    }

    // MARK: - Levels

    public func settings(for level: Level) -> LevelSettings {
        switch level {
        case .easy:
            // Sees only its own next move, and often plays a worse one.
            LevelSettings(limits: SearchLimits(depth: 1, time: .milliseconds(300)), chance: 0.5, margin: 250)
        case .medium:
            LevelSettings(limits: SearchLimits(depth: 4, time: .milliseconds(1000)), chance: 0.08, margin: 40)
        case .hard:
            LevelSettings(limits: SearchLimits(time: hardTime))
        }
    }
}
