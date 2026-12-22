import Foundation

/// No.2 Dots and Boxes: 6 by 6 dots, so 5 by 5 boxes. A move is one line between two
/// neighbouring dots. Completing a box claims it and the same player draws again.
///
/// Lines are numbered 0..<60: the 30 across first (row of dots by column of box), then the
/// 30 up and down. Boxes are numbered row by row, 0..<25.
public struct DotsAndBoxes: Game {
    public static let dots = 6
    public static let size = 5
    public static let lineCount = 60
    public static let boxCount = 25

    public struct State: Hashable, Codable, Sendable {
        /// Bit `n` is set once line `n` is drawn.
        public var lines: UInt64
        /// Boxes claimed by each side, bit `n` for box `n`.
        public var black: UInt32
        public var white: UInt32
        public var toMove: Side
        /// The side that just claimed a box and so goes again. Shows "Box. Go again."
        /// It takes no part in what a position is, so is left out of equality.
        public var isGoingAgain: Bool

        public init(lines: UInt64 = 0, black: UInt32 = 0, white: UInt32 = 0,
                    toMove: Side = .black, isGoingAgain: Bool = false) {
            self.lines = lines
            self.black = black
            self.white = white
            self.toMove = toMove
            self.isGoingAgain = isGoingAgain
        }

        public static func == (a: State, b: State) -> Bool {
            a.lines == b.lines && a.black == b.black && a.white == b.white && a.toMove == b.toMove
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(lines)
            hasher.combine(black)
            hasher.combine(white)
            hasher.combine(toMove)
        }

        public func boxes(of side: Side) -> Int {
            (side == .black ? black : white).nonzeroBitCount
        }

        public func isDrawn(_ line: Int) -> Bool { lines & (1 << UInt64(line)) != 0 }

        /// Who claimed `box`, nil if nobody has.
        public func owner(of box: Int) -> Side? {
            let bit: UInt32 = 1 << UInt32(box)
            return black & bit != 0 ? .black : white & bit != 0 ? .white : nil
        }
    }

    public typealias Move = Int

    public init() {}

    // MARK: - Layout

    /// The line across the top of `box` is `across(row, column)`; the one below it is `across(row + 1, column)`.
    public static func across(row: Int, column: Int) -> Int { row * size + column }
    /// The line down the left of `box` is `down(row, column)`; the one on its right is `down(row, column + 1)`.
    public static func down(row: Int, column: Int) -> Int { 30 + row * dots + column }

    public static func isAcross(_ line: Int) -> Bool { line < 30 }

    /// The two dots a line joins, as (row, column) pairs.
    public static func ends(of line: Int) -> (from: (row: Int, column: Int), to: (row: Int, column: Int)) {
        if line < 30 {
            let row = line / size, column = line % size
            return ((row, column), (row, column + 1))
        }
        let row = (line - 30) / dots, column = (line - 30) % dots
        return ((row, column), (row + 1, column))
    }

    /// The four lines round a box.
    public static func sides(of box: Int) -> [Int] {
        let row = box / size, column = box % size
        return [across(row: row, column: column), across(row: row + 1, column: column),
                down(row: row, column: column), down(row: row, column: column + 1)]
    }

    /// The boxes a line borders: one on the edge, two inside.
    public static func boxes(beside line: Int) -> [Int] {
        if line < 30 {
            let row = line / size, column = line % size
            return [row > 0 ? (row - 1) * size + column : nil, row < size ? row * size + column : nil]
                .compactMap { $0 }
        }
        let row = (line - 30) / dots, column = (line - 30) % dots
        return [column > 0 ? row * size + column - 1 : nil, column < size ? row * size + column : nil]
            .compactMap { $0 }
    }

    private static let boxMasks: [UInt64] = (0..<boxCount).map { box in
        sides(of: box).reduce(0) { $0 | 1 << UInt64($1) }
    }

    private static let neighbours: [[Int]] = (0..<lineCount).map { boxes(beside: $0) }

    private static let allLines: UInt64 = (1 << 60) - 1

    /// How many of a box's sides are drawn.
    public static func sidesDrawn(of box: Int, in state: State) -> Int {
        (state.lines & boxMasks[box]).nonzeroBitCount
    }

    /// The boxes `line` would complete if drawn now.
    public func completed(by line: Int, in state: State) -> [Int] {
        let lines = state.lines | 1 << UInt64(line)
        return Self.neighbours[line].filter { lines & Self.boxMasks[$0] == Self.boxMasks[$0] }
    }

    // MARK: - Rules

    public func initialState() -> State { State() }

    public func sideToMove(in state: State) -> Side { state.toMove }

    /// Lines that complete a box come first, then the ones that give nothing away, then the rest.
    /// That is also the best order to search in.
    public func legalMoves(in state: State) -> [Int] {
        guard outcome(of: state) == .ongoing else { return [] }
        var takes: [Int] = []
        var safe: [Int] = []
        var gives: [Int] = []
        for line in 0..<Self.lineCount where !state.isDrawn(line) {
            var worst = 0
            for box in Self.neighbours[line] {
                worst = max(worst, Self.sidesDrawn(of: box, in: state))
            }
            if worst == 3 { takes.append(line) } else if worst == 2 { gives.append(line) } else { safe.append(line) }
        }
        return takes + safe + gives
    }

    public func applying(_ move: Int, to state: State) -> State {
        var next = state
        let done = completed(by: move, in: state)
        next.lines |= 1 << UInt64(move)
        for box in done {
            if state.toMove == .black { next.black |= 1 << UInt32(box) } else { next.white |= 1 << UInt32(box) }
        }
        next.isGoingAgain = !done.isEmpty
        if done.isEmpty { next.toMove = state.toMove.opponent }
        return next
    }

    public func outcome(of state: State) -> Outcome {
        guard state.lines == Self.allLines else { return .ongoing }
        let black = state.boxes(of: .black), white = state.boxes(of: .white)
        return black == white ? .draw : .win(black > white ? .black : .white)
    }

    // MARK: - Evaluation

    /// A box in the bag is worth this much, in points.
    private static let boxValue = 100
    /// A box the side to move can take at once is nearly as good as taken.
    private static let ripeValue = 80

    public func evaluate(_ state: State, for side: Side) -> Int {
        var ripe = 0
        for box in 0..<Self.boxCount where Self.sidesDrawn(of: box, in: state) == 3 && state.owner(of: box) == nil {
            ripe += 1
        }
        var score = Self.boxValue * (state.boxes(of: .black) - state.boxes(of: .white))
        score += (state.toMove == .black ? 1 : -1) * Self.ripeValue * ripe
        return side == .black ? score : -score
    }

    // MARK: - Levels

    public func settings(for level: Level) -> LevelSettings {
        switch level {
        case .easy:
            // Sees a reply or two, but is happy to hand over a box now and then.
            LevelSettings(limits: SearchLimits(depth: 2, time: .milliseconds(300)), chance: 0.5, margin: 120)
        case .medium:
            LevelSettings(limits: SearchLimits(depth: 5, time: .milliseconds(1000)), chance: 0.1, margin: 20)
        case .hard:
            LevelSettings(limits: SearchLimits(time: hardTime))
        }
    }

    /// How long Hard may think. The computer never keeps a player waiting longer than two seconds.
    public var hardTime: Duration = .milliseconds(1800)

    public init(hardTime: Duration) {
        self.hardTime = hardTime
    }
}
