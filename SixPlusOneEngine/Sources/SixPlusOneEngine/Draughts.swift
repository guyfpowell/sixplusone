import Foundation

/// No.6 Draughts (Checkers in the US): 8 by 8, twelve pieces each, black moves first.
///
/// Squares are numbered along the rows from the top left, 0 to 63, as in Reversi. Only the
/// dark squares are played on: those where row plus column is odd. Black starts at the
/// bottom and moves up the board; white starts at the top and moves down.
///
/// A move is one step: a slide, or one jump. A turn that takes several pieces is several
/// moves with the same side to move, and only the piece that has just jumped may go on.
/// The pieces jumped stay on the board, and cannot be jumped again, until the turn ends.
public struct Draughts: Game {
    public static let size = 8
    public static let squareCount = size * size
    public static let piecesEach = 12
    /// A game is drawn when each side has made 40 moves without a capture or a crowning.
    public static let drawAfter = 80

    /// One step: a slide to a neighbouring square, or a jump over a piece.
    public struct Move: Hashable, Codable, Sendable {
        public var from: Int
        public var to: Int

        public init(from: Int, to: Int) {
            self.from = from
            self.to = to
        }

        public var isJump: Bool { abs(to - from) > 9 }

        /// The square jumped over, for a jump.
        public var over: Int { (from + to) / 2 }
    }

    /// What the last step did, for showing it. It takes no part in what a position is.
    public struct Note: Hashable, Codable, Sendable {
        public var from: Int?
        public var to: Int?
        /// The pieces taken when the last turn ended, as a bitboard.
        public var captured: UInt64
        /// The last step crowned a piece.
        public var crowned: Bool

        public init(from: Int? = nil, to: Int? = nil, captured: UInt64 = 0, crowned: Bool = false) {
            self.from = from
            self.to = to
            self.captured = captured
            self.crowned = crowned
        }

        public static let none = Note()
    }

    public struct State: Hashable, Codable, Sendable {
        public var black: UInt64
        public var white: UInt64
        /// The kings of both sides.
        public var kings: UInt64
        public var toMove: Side
        /// The piece in the middle of a run of jumps, which alone may jump next.
        public var jumper: Int?
        /// Pieces jumped this turn. They are still on the board, and leave when the turn ends.
        public var taken: UInt64
        /// Steps since a piece was taken or crowned.
        public var quiet: Int
        public var note: Note

        public init(black: UInt64, white: UInt64, kings: UInt64 = 0, toMove: Side,
                    jumper: Int? = nil, taken: UInt64 = 0, quiet: Int = 0, note: Note = .none) {
            self.black = black
            self.white = white
            self.kings = kings
            self.toMove = toMove
            self.jumper = jumper
            self.taken = taken
            self.quiet = quiet
            self.note = note
        }

        /// The step count only matters near the limit, so positions that differ only in it
        /// before then are the same position to the search.
        private var quietKey: Int { quiet >= Draughts.drawAfter - 10 ? quiet : 0 }

        public static func == (lhs: State, rhs: State) -> Bool {
            lhs.black == rhs.black && lhs.white == rhs.white && lhs.kings == rhs.kings
                && lhs.toMove == rhs.toMove && lhs.jumper == rhs.jumper && lhs.taken == rhs.taken
                && lhs.quietKey == rhs.quietKey
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(black)
            hasher.combine(white)
            hasher.combine(kings)
            hasher.combine(toMove)
            hasher.combine(jumper)
            hasher.combine(taken)
            hasher.combine(quietKey)
        }

        public func pieces(of side: Side) -> UInt64 { side == .black ? black : white }

        /// How many pieces `side` has on the board, not counting any just jumped.
        public func count(of side: Side) -> Int { (pieces(of: side) & ~taken).nonzeroBitCount }

        public var occupied: UInt64 { black | white }

        public func piece(at square: Int) -> Side? {
            let bit = Draughts.bit(square)
            return black & bit != 0 ? .black : white & bit != 0 ? .white : nil
        }

        public func isKing(at square: Int) -> Bool { kings & Draughts.bit(square) != 0 }

        /// Whether the piece on `square` has been jumped this turn.
        public func isTaken(_ square: Int) -> Bool { taken & Draughts.bit(square) != 0 }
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
    /// The dark squares, which are the ones played on.
    public static func isPlayable(_ square: Int) -> Bool { (row(of: square) + column(of: square)) % 2 == 1 }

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

    /// The row a side's pieces are crowned on.
    public static func crownRow(of side: Side) -> Int { side == .black ? 0 : size - 1 }

    /// The square one step away: direction 0 is up and left, 1 up and right, 2 down and left,
    /// 3 down and right. Nil at the edge.
    private static let neighbour: [[Int]] = (0 ..< 4).map { direction in
        let rowStep = direction < 2 ? -1 : 1
        let columnStep = direction % 2 == 0 ? -1 : 1
        return (0 ..< squareCount).map { square in
            let row = row(of: square) + rowStep
            let column = column(of: square) + columnStep
            return (0 ..< size).contains(row) && (0 ..< size).contains(column) ? Self.square(row: row, column: column) : -1
        }
    }

    /// The directions a piece may move and jump in.
    private static func directions(black isBlack: Bool, king: Bool) -> [Int] {
        king ? [0, 1, 2, 3] : isBlack ? [0, 1] : [2, 3]
    }

    // MARK: - Rules

    public func initialState() -> State {
        var black: UInt64 = 0
        var white: UInt64 = 0
        for square in 0 ..< Self.squareCount where Self.isPlayable(square) {
            if Self.row(of: square) <= 2 { white |= Self.bit(square) }
            if Self.row(of: square) >= 5 { black |= Self.bit(square) }
        }
        return State(black: black, white: white, toMove: .black)
    }

    public func sideToMove(in state: State) -> Side { state.toMove }

    public func legalMoves(in state: State) -> [Move] {
        let moves = Self.moves(in: state)
        guard moves.count > 1 else { return moves }
        var scored: [(move: Move, score: Int)] = []
        for move in moves { scored.append((move, Self.orderScore(move, in: state))) }
        scored.sort { (x: (move: Move, score: Int), y: (move: Move, score: Int)) -> Bool in
            if x.score != y.score { return x.score > y.score }
            if x.move.from != y.move.from { return x.move.from < y.move.from }
            return x.move.to < y.move.to
        }
        return scored.map { $0.move }
    }

    /// Every legal move, in no particular order. Empty once the game is over.
    private static func moves(in state: State) -> [Move] {
        state.quiet >= drawAfter ? [] : playableMoves(in: state)
    }

    /// The moves there would be, whatever the draw count says.
    private static func playableMoves(in state: State) -> [Move] {
        let jumps = jumps(in: state)
        if !jumps.isEmpty || state.jumper != nil { return jumps }
        return slides(in: state)
    }

    /// The jumps the side to move may make: by the jumper alone in the middle of a run.
    private static func jumps(in state: State) -> [Move] {
        if let jumper = state.jumper { return jumps(from: jumper, in: state) }
        var result: [Move] = []
        var rest = state.pieces(of: state.toMove)
        while rest != 0 {
            result += jumps(from: rest.trailingZeroBitCount, in: state)
            rest &= rest - 1
        }
        return result
    }

    private static func jumps(from square: Int, in state: State) -> [Move] {
        let isBlack = state.toMove == .black
        let enemy = state.pieces(of: state.toMove.opponent) & ~state.taken
        let occupied = state.occupied
        var result: [Move] = []
        for direction in directions(black: isBlack, king: state.isKing(at: square)) {
            let over = neighbour[direction][square]
            guard over >= 0, enemy & bit(over) != 0 else { continue }
            let land = neighbour[direction][over]
            if land >= 0, occupied & bit(land) == 0 { result.append(Move(from: square, to: land)) }
        }
        return result
    }

    private static func slides(in state: State) -> [Move] {
        let isBlack = state.toMove == .black
        let empty = ~state.occupied
        var result: [Move] = []
        var rest = state.pieces(of: state.toMove)
        while rest != 0 {
            let square = rest.trailingZeroBitCount
            rest &= rest - 1
            for direction in directions(black: isBlack, king: state.isKing(at: square)) {
                let target = neighbour[direction][square]
                if target >= 0, empty & bit(target) != 0 { result.append(Move(from: square, to: target)) }
            }
        }
        return result
    }

    /// Whether the side to move must jump: a capture is on.
    public static func mustJump(in state: State) -> Bool {
        state.quiet < drawAfter && !jumps(in: state).isEmpty
    }

    /// Where the piece on `square` may go now, as a bitboard. Only jumps while a capture is on.
    public static func destinations(from square: Int, in state: State) -> UInt64 {
        moves(in: state).reduce(0) { $1.from == square ? $0 | bit($1.to) : $0 }
    }

    public func applying(_ move: Move, to state: State) -> State {
        let side = state.toMove
        let from = Self.bit(move.from)
        let to = Self.bit(move.to)
        var black = state.black
        var white = state.white
        var kings = state.kings
        var taken = state.taken

        if side == .black { black = black & ~from | to } else { white = white & ~from | to }
        let wasKing = kings & from != 0
        if wasKing { kings = kings & ~from | to }

        var note = Note(from: move.from, to: move.to)
        if move.isJump { taken |= Self.bit(move.over) }
        if !wasKing && Self.row(of: move.to) == Self.crownRow(of: side) {
            kings |= to
            note.crowned = true
        }

        var next = State(black: black, white: white, kings: kings, toMove: side,
                         jumper: nil, taken: taken, quiet: move.isJump || note.crowned ? 0 : state.quiet + 1,
                         note: note)
        // A run of jumps goes on, unless the piece was crowned.
        if move.isJump && !note.crowned {
            next.jumper = move.to
            if !Self.jumps(from: move.to, in: next).isEmpty { return next }
        }

        // The turn is over: the pieces jumped leave the board.
        next.jumper = nil
        next.taken = 0
        next.note.captured = taken
        if side == .black { next.white &= ~taken } else { next.black &= ~taken }
        next.kings &= ~taken
        next.toMove = side.opponent
        return next
    }

    public func outcome(of state: State) -> Outcome {
        // A side with no piece or no move has lost, even on the move that would draw.
        if Self.playableMoves(in: state).isEmpty { return .win(state.toMove.opponent) }
        return state.quiet >= Self.drawAfter ? .draw : .ongoing
    }

    // MARK: - Move order

    private static func orderScore(_ move: Move, in state: State) -> Int {
        let side = state.toMove
        let isKing = state.isKing(at: move.from)
        var score = 0
        if move.isJump { score += 1000 }
        if !isKing && row(of: move.to) == crownRow(of: side) { score += 500 }
        let rowTo = row(of: move.to)
        let columnTo = column(of: move.to)
        // Towards the middle, and men forward.
        score += 6 - abs(2 * rowTo - 7) - abs(2 * columnTo - 7)
        if !isKing {
            score += 10 * (side == .black ? row(of: move.from) - rowTo : rowTo - row(of: move.from))
            // The back row guards against crowning.
            if row(of: move.from) == (side == .black ? size - 1 : 0) { score -= 12 }
        }
        return score
    }

    // MARK: - Evaluation

    private static let centre: UInt64 = {
        var board: UInt64 = 0
        for square in 0 ..< squareCount where isPlayable(square) {
            let row = row(of: square), column = column(of: square)
            if (2 ... 5).contains(row) && (2 ... 5).contains(column) { board |= bit(square) }
        }
        return board
    }()

    /// The two back-row squares worth keeping filled: they hold off a crowning.
    private static let blackGuard = bit(58) | bit(62)
    private static let whiteGuard = bit(1) | bit(5)

    public func evaluate(_ state: State, for side: Side) -> Int {
        var score = 0
        let live = ~state.taken
        for owner in Side.allCases {
            let sign = owner == .black ? 1 : -1
            var value = 0
            let own = state.pieces(of: owner) & live
            var rest = own
            while rest != 0 {
                let square = rest.trailingZeroBitCount
                rest &= rest - 1
                let advance = owner == .black ? Self.size - 1 - Self.row(of: square) : Self.row(of: square)
                if state.isKing(at: square) {
                    value += 170
                } else {
                    value += 100 + 4 * advance
                    // A man one step from crowning is nearly a king.
                    if advance == Self.size - 2 { value += 25 }
                }
            }
            value += 5 * (own & Self.centre).nonzeroBitCount
            let guarded = owner == .black ? Self.blackGuard : Self.whiteGuard
            value += 8 * (own & guarded & ~state.kings).nonzeroBitCount
            score += sign * value
        }
        // A capture waiting to be made is, most often, a piece won.
        if Self.mustJump(in: state) { score += state.toMove == .black ? 60 : -60 }
        return side == .black ? score : -score
    }

    // MARK: - Levels

    public func settings(for level: Level) -> LevelSettings {
        switch level {
        case .easy:
            // Sees only its own next step, and often plays a worse one.
            LevelSettings(limits: SearchLimits(depth: 1, time: .milliseconds(300)), chance: 0.5, margin: 130)
        case .medium:
            LevelSettings(limits: SearchLimits(depth: 6, time: .milliseconds(1000)), chance: 0.08, margin: 30)
        case .hard:
            LevelSettings(limits: SearchLimits(time: hardTime))
        }
    }
}
