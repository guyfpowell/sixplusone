import Foundation

/// No.1 Four in a Row: 7 columns, 6 rows. A move is the column a piece is dropped into.
///
/// Each side is a bitboard with seven bits to a column: six cells, bottom first, and one
/// that is always empty, so that a shift never carries a line from one column into the next.
public struct FourInARow: Game {
    public static let columns = 7
    public static let rows = 6

    /// A place on the board. Row 0 is at the bottom, where pieces come to rest.
    public struct Cell: Hashable, Codable, Sendable {
        public let column: Int
        public let row: Int

        public init(column: Int, row: Int) {
            self.column = column
            self.row = row
        }
    }

    public struct State: Hashable, Codable, Sendable {
        public var black: UInt64
        public var white: UInt64

        public init(black: UInt64 = 0, white: UInt64 = 0) {
            self.black = black
            self.white = white
        }

        var occupied: UInt64 { black | white }

        /// Pieces played so far.
        public var count: Int { occupied.nonzeroBitCount }

        /// How many pieces are in `column`.
        public func height(of column: Int) -> Int {
            ((occupied >> UInt64(column * 7)) & 0x3F).nonzeroBitCount
        }

        public func piece(at cell: Cell) -> Side? {
            let bit = FourInARow.bit(column: cell.column, row: cell.row)
            return black & bit != 0 ? .black : white & bit != 0 ? .white : nil
        }
    }

    public typealias Move = Int

    /// How long Hard may think. The computer never keeps a player waiting longer than two seconds.
    public var hardTime: Duration

    public init(hardTime: Duration = .milliseconds(1800)) {
        self.hardTime = hardTime
    }

    /// The bit for a cell, for building positions.
    public static func bit(column: Int, row: Int) -> UInt64 {
        1 << UInt64(column * 7 + row)
    }

    // MARK: - Rules

    /// Centre first, which is also the best order to search in.
    private static let order = [3, 2, 4, 1, 5, 0, 6]

    public func initialState() -> State { State() }

    public func sideToMove(in state: State) -> Side {
        state.count % 2 == 0 ? .black : .white
    }

    public func legalMoves(in state: State) -> [Int] {
        guard outcome(of: state) == .ongoing else { return [] }
        return Self.order.filter { state.height(of: $0) < Self.rows }
    }

    public func applying(_ move: Int, to state: State) -> State {
        var next = state
        let bit = Self.bit(column: move, row: state.height(of: move))
        if sideToMove(in: state) == .black { next.black |= bit } else { next.white |= bit }
        return next
    }

    public func outcome(of state: State) -> Outcome {
        if Self.hasLine(state.black) { return .win(.black) }
        if Self.hasLine(state.white) { return .win(.white) }
        return state.count == Self.columns * Self.rows ? .draw : .ongoing
    }

    /// Four in a line: up, along, and both diagonals.
    private static func hasLine(_ pieces: UInt64) -> Bool {
        for step in [1, 7, 6, 8] as [UInt64] {
            let pairs = pieces & (pieces >> step)
            if pairs & (pairs >> (2 * step)) != 0 { return true }
        }
        return false
    }

    /// The row a piece dropped into `column` comes to rest in, nil if the column is full.
    public func landing(in column: Int, of state: State) -> Int? {
        let height = state.height(of: column)
        return height < Self.rows ? height : nil
    }

    /// Every piece that is part of a line of four, for lighting the win. Empty if there is none.
    public func winningCells(in state: State) -> [Cell] {
        let pieces: UInt64
        switch outcome(of: state) {
        case .win(.black): pieces = state.black
        case .win(.white): pieces = state.white
        default: return []
        }
        let lit = Self.windows.filter { pieces & $0 == $0 }.reduce(0, |)
        return (0..<Self.columns).flatMap { column in
            (0..<Self.rows).compactMap { row in
                lit & Self.bit(column: column, row: row) != 0 ? Cell(column: column, row: row) : nil
            }
        }
    }

    // MARK: - Evaluation

    /// Every line of four cells on the board: 69 of them.
    private static let windows: [UInt64] = {
        var result: [UInt64] = []
        for (dc, dr) in [(1, 0), (0, 1), (1, 1), (1, -1)] {
            for column in 0..<columns {
                for row in 0..<rows {
                    let endColumn = column + 3 * dc
                    let endRow = row + 3 * dr
                    guard (0..<columns).contains(endColumn), (0..<rows).contains(endRow) else { continue }
                    result.append((0..<4).reduce(0) {
                        $0 | bit(column: column + $1 * dc, row: row + $1 * dr)
                    })
                }
            }
        }
        return result
    }()

    /// What a line is worth by how many of one side's pieces are in it, with none of the other's.
    private static let weights = [0, 1, 6, 30, 0]

    public func evaluate(_ state: State, for side: Side) -> Int {
        var score = 0
        for window in Self.windows {
            let black = (state.black & window).nonzeroBitCount
            let white = (state.white & window).nonzeroBitCount
            if white == 0 { score += Self.weights[black] }
            if black == 0 { score -= Self.weights[white] }
        }
        // Having the move is worth a little.
        score += sideToMove(in: state) == .black ? 4 : -4
        return side == .black ? score : -score
    }

    // MARK: - Levels

    public func settings(for level: Level) -> LevelSettings {
        switch level {
        case .easy:
            // Looks one reply ahead, so it takes a win and stops a plain one, but not a trap.
            LevelSettings(limits: SearchLimits(depth: 2, time: .milliseconds(300)), chance: 0.5, margin: 40)
        case .medium:
            LevelSettings(limits: SearchLimits(depth: 6, time: .milliseconds(1000)), chance: 0.1, margin: 10)
        case .hard:
            LevelSettings(limits: SearchLimits(time: hardTime))
        }
    }
}
