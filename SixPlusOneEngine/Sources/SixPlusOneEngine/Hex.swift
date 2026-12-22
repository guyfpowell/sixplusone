import Foundation

/// No.7 Hex: 9 by 9 hexagons in a diamond. Black joins the top and bottom edges, white the
/// left and right. Black moves first, and white may take black's first stone instead of
/// playing (the swap). Hex cannot be drawn.
///
/// Cells are numbered along the rows from the top left, 0 to 80. Cell (row, column) touches
/// (row, column ± 1), (row ± 1, column), (row - 1, column + 1) and (row + 1, column - 1).
/// Row 0 is black's top edge and column 0 is white's left edge.
public struct Hex: Game {
    public static let size = 9
    public static let cellCount = size * size

    public enum Move: Hashable, Codable, Sendable {
        /// A stone on an empty cell.
        case place(Int)
        /// White takes black's first stone: it becomes white, on the cell mirrored across the
        /// board's diagonal, and black plays next.
        case swap
    }

    /// A set of cells, 81 bits.
    public struct Cells: Hashable, Codable, Sendable {
        var low: UInt64 = 0
        var high: UInt64 = 0

        public init() {}

        public func contains(_ cell: Int) -> Bool {
            cell < 64 ? (low >> UInt64(cell)) & 1 != 0 : (high >> UInt64(cell - 64)) & 1 != 0
        }

        public func inserting(_ cell: Int) -> Cells {
            var result = self
            if cell < 64 { result.low |= 1 << UInt64(cell) } else { result.high |= 1 << UInt64(cell - 64) }
            return result
        }

        public func removing(_ cell: Int) -> Cells {
            var result = self
            if cell < 64 { result.low &= ~(1 << UInt64(cell)) } else { result.high &= ~(1 << UInt64(cell - 64)) }
            return result
        }

        public var count: Int { low.nonzeroBitCount + high.nonzeroBitCount }

        /// The cells in ascending order.
        public var cells: [Int] {
            var result: [Int] = []
            result.reserveCapacity(count)
            var rest = low
            while rest != 0 {
                result.append(rest.trailingZeroBitCount)
                rest &= rest - 1
            }
            rest = high
            while rest != 0 {
                result.append(64 + rest.trailingZeroBitCount)
                rest &= rest - 1
            }
            return result
        }
    }

    public struct State: Hashable, Codable, Sendable {
        public private(set) var black: Cells
        public private(set) var white: Cells
        public private(set) var toMove: Side
        /// Who has joined their edges, if anyone has.
        public private(set) var winner: Side?
        /// The cell the last move put a stone on. It takes no part in what a position is.
        public private(set) var last: Int?

        /// A position, for starting from somewhere. The winner is worked out.
        public init(black: Cells, white: Cells, toMove: Side, last: Int? = nil) {
            self.black = black
            self.white = white
            self.toMove = toMove
            self.last = last
            winner = Hex.connects(black, side: .black) ? .black : Hex.connects(white, side: .white) ? .white : nil
        }

        fileprivate init(black: Cells, white: Cells, toMove: Side, winner: Side?, last: Int?) {
            self.black = black
            self.white = white
            self.toMove = toMove
            self.winner = winner
            self.last = last
        }

        public static func == (lhs: State, rhs: State) -> Bool {
            lhs.black == rhs.black && lhs.white == rhs.white && lhs.toMove == rhs.toMove
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(black)
            hasher.combine(white)
            hasher.combine(toMove)
        }

        public func stones(of side: Side) -> Cells { side == .black ? black : white }
        public func count(of side: Side) -> Int { stones(of: side).count }

        public func stone(at cell: Int) -> Side? {
            black.contains(cell) ? .black : white.contains(cell) ? .white : nil
        }

        public func isEmpty(_ cell: Int) -> Bool { !black.contains(cell) && !white.contains(cell) }
    }

    /// How long Hard may think. The computer never keeps a player waiting longer than two seconds.
    public var hardTime: Duration

    public init(hardTime: Duration = .milliseconds(1800)) {
        self.hardTime = hardTime
    }

    // MARK: - Cells

    public static func cell(row: Int, column: Int) -> Int { row * size + column }
    public static func row(of cell: Int) -> Int { cell / size }
    public static func column(of cell: Int) -> Int { cell % size }

    /// The cell a stone moves to when taken in the swap: mirrored across the diagonal.
    public static func mirror(_ cell: Int) -> Int { self.cell(row: column(of: cell), column: row(of: cell)) }

    /// The cells that touch `cell`.
    public static func neighbours(of cell: Int) -> [Int] { tables.neighbours[cell] }

    /// Whether `side` has a stone on its own edge at `cell`.
    public static func isOnEdge(_ cell: Int, of side: Side) -> Bool {
        side == .black ? row(of: cell) == 0 || row(of: cell) == size - 1
            : column(of: cell) == 0 || column(of: cell) == size - 1
    }

    // MARK: - Rules

    public func initialState() -> State {
        State(black: Cells(), white: Cells(), toMove: .black, winner: nil, last: nil)
    }

    public func sideToMove(in state: State) -> Side { state.toMove }

    /// Whether white may take black's first stone: only on white's first turn.
    public static func offersSwap(in state: State) -> Bool {
        state.winner == nil && state.toMove == .white && state.black.count == 1 && state.white.count == 0
    }

    /// Whether white has just taken black's first stone. Black always has a stone once play
    /// has begun, so a board with only one white stone can only come from the swap.
    public static func wasSwapped(_ state: State) -> Bool {
        state.black.count == 0 && state.white.count == 1
    }

    public func legalMoves(in state: State) -> [Move] {
        guard state.winner == nil else { return [] }
        let swap = Self.offersSwap(in: state)
        var moves: [Move] = []
        moves.reserveCapacity(Self.cellCount + 1)

        // Cells beside a stone first, then the rest, each nearest the middle first.
        var near = [Bool](repeating: false, count: Self.cellCount)
        for cell in state.black.cells + state.white.cells {
            for other in Self.tables.neighbours[cell] { near[other] = true }
            for bridge in Self.tables.bridges[cell] { near[bridge.to] = true }
        }
        if swap && Self.isCentral(state.black.cells[0]) { moves.append(.swap) }
        for cell in Self.tables.order where near[cell] && state.isEmpty(cell) { moves.append(.place(cell)) }
        for cell in Self.tables.order where !near[cell] && state.isEmpty(cell) { moves.append(.place(cell)) }
        if swap && !Self.isCentral(state.black.cells[0]) { moves.append(.swap) }
        return moves
    }

    public func applying(_ move: Move, to state: State) -> State {
        var black = state.black
        var white = state.white
        let placed: Int
        switch move {
        case .swap:
            let cell = Self.mirror(state.black.cells[0])
            black = Cells()
            white = Cells().inserting(cell)
            placed = cell
        case .place(let cell):
            placed = cell
            if state.toMove == .black { black = black.inserting(cell) } else { white = white.inserting(cell) }
        }
        let mover = state.toMove
        let stones = mover == .black ? black : white
        let won = stones.count >= Self.size && Self.connects(stones, side: mover)
        return State(black: black, white: white, toMove: mover.opponent,
                     winner: won ? mover : nil, last: placed)
    }

    public func outcome(of state: State) -> Outcome {
        state.winner.map { .win($0) } ?? .ongoing
    }

    // MARK: - Connection

    /// Whether `stones` join `side`'s two edges.
    static func connects(_ stones: Cells, side: Side) -> Bool {
        guard stones.count >= size else { return false }
        var seen = [Bool](repeating: false, count: cellCount)
        var stack: [Int] = []
        for cell in tables.sources(side) where stones.contains(cell) {
            seen[cell] = true
            stack.append(cell)
        }
        while let cell = stack.popLast() {
            if isOnEdge(cell, of: side), (side == .black ? row(of: cell) : column(of: cell)) == size - 1 { return true }
            for other in tables.neighbours[cell] where !seen[other] && stones.contains(other) {
                seen[other] = true
                stack.append(other)
            }
        }
        return false
    }

    /// The winner's chain of stones from edge to edge, shortest first to last. Empty if nobody has won.
    public static func winningChain(in state: State) -> [Int] {
        guard let side = state.winner else { return [] }
        let stones = state.stones(of: side)
        var parent = [Int](repeating: -2, count: cellCount)
        var queue: [Int] = []
        for cell in tables.sources(side) where stones.contains(cell) {
            parent[cell] = -1
            queue.append(cell)
        }
        var head = 0
        while head < queue.count {
            let cell = queue[head]
            head += 1
            if (side == .black ? row(of: cell) : column(of: cell)) == size - 1 {
                var chain: [Int] = []
                var at = cell
                while at != -1 {
                    chain.append(at)
                    at = parent[at]
                }
                return chain.reversed()
            }
            for other in tables.neighbours[cell] where parent[other] == -2 && stones.contains(other) {
                parent[other] = cell
                queue.append(other)
            }
        }
        return []
    }

    // MARK: - Tables

    struct Bridge: Sendable {
        let to: Int
        let a: Int
        let b: Int
    }

    struct Tables: Sendable {
        var neighbours: [[Int]] = []
        var bridges: [[Bridge]] = []
        /// Nearest the middle first.
        var order: [Int] = []
        /// How close a cell is to the middle: 4 in the middle, 0 four steps out and beyond.
        var centrality: [Int] = []
        var blackSources: [Int] = []
        var whiteSources: [Int] = []
        /// Cells one row in from a source edge, with the two edge cells they touch.
        var blackSourceBridges: [(cell: Int, a: Int, b: Int)] = []
        var whiteSourceBridges: [(cell: Int, a: Int, b: Int)] = []
        var blackTargetBridges: [(cell: Int, a: Int, b: Int)] = []
        var whiteTargetBridges: [(cell: Int, a: Int, b: Int)] = []
        var blackTargets: [Int] = []
        var whiteTargets: [Int] = []

        func sources(_ side: Side) -> [Int] { side == .black ? blackSources : whiteSources }
    }

    static let tables: Tables = {
        let n = size
        var t = Tables()
        let steps = [(0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1), (1, 0)]
        // Two cells away, sharing two neighbours: each pair of steps beside each other.
        let jumps: [(to: (Int, Int), via: ((Int, Int), (Int, Int)))] = [
            ((-1, 2), ((0, 1), (-1, 1))), ((-2, 1), ((-1, 1), (-1, 0))), ((-1, -1), ((-1, 0), (0, -1))),
            ((1, -2), ((0, -1), (1, -1))), ((2, -1), ((1, -1), (1, 0))), ((1, 1), ((1, 0), (0, 1))),
        ]
        func inside(_ r: Int, _ c: Int) -> Bool { r >= 0 && r < n && c >= 0 && c < n }

        for r in 0 ..< n {
            for c in 0 ..< n {
                t.neighbours.append(steps.compactMap { inside(r + $0.0, c + $0.1) ? (r + $0.0) * n + c + $0.1 : nil })
                t.bridges.append(jumps.compactMap { jump in
                    guard inside(r + jump.to.0, c + jump.to.1) else { return nil }
                    return Bridge(to: (r + jump.to.0) * n + c + jump.to.1,
                                  a: (r + jump.via.0.0) * n + c + jump.via.0.1,
                                  b: (r + jump.via.1.0) * n + c + jump.via.1.1)
                })
            }
        }

        // Nearest the middle first, then by cell number.
        func distanceFromMiddle(_ cell: Int) -> Int {
            let dr = cell / n - n / 2
            let dc = cell % n - n / 2
            return (abs(dr) + abs(dc) + abs(dr + dc)) / 2
        }
        t.order = (0 ..< n * n).sorted {
            let (x, y) = (distanceFromMiddle($0), distanceFromMiddle($1))
            return x != y ? x < y : $0 < $1
        }

        t.centrality = (0 ..< n * n).map { max(0, 4 - distanceFromMiddle($0)) }

        for i in 0 ..< n {
            t.blackSources.append(i)
            t.blackTargets.append((n - 1) * n + i)
            t.whiteSources.append(i * n)
            t.whiteTargets.append(i * n + n - 1)
        }
        // A cell one row in touches two cells of the edge, and is joined to it for free
        // while both are empty.
        for i in 0 ..< n {
            if i + 1 < n {
                t.blackSourceBridges.append((cell: n + i, a: i, b: i + 1))
                t.blackTargetBridges.append((cell: (n - 2) * n + i + 1, a: (n - 1) * n + i, b: (n - 1) * n + i + 1))
                t.whiteSourceBridges.append((cell: i * n + 1, a: i * n, b: (i + 1) * n))
                t.whiteTargetBridges.append((cell: (i + 1) * n + n - 2, a: i * n + n - 1, b: (i + 1) * n + n - 1))
            }
        }
        return t
    }()

    /// Whether a cell is within two of the middle, where a first stone is too strong to leave.
    static func isCentral(_ cell: Int) -> Bool {
        let dr = cell / size - size / 2
        let dc = cell % size - size / 2
        return (abs(dr) + abs(dc) + abs(dr + dc)) / 2 <= 2
    }

    // MARK: - Evaluation

    /// How many more stones `side` needs to join its edges, counting a bridge (two empty cells
    /// shared by two cells) as already joined. `board` holds 0 for empty, 1 for black, 2 for white.
    static func distance(_ board: [UInt8], for side: Side) -> Int {
        let infinity = 1_000
        let own: UInt8 = side == .black ? 1 : 2
        @inline(__always) func cost(_ cell: Int) -> Int {
            board[cell] == own ? 0 : board[cell] == 0 ? 1 : infinity
        }

        var dist = [Int](repeating: infinity, count: cellCount)
        var current: [Int] = []
        var next: [Int] = []
        var level = 0
        // A cell at the level being worked on goes on `current`, one further on `next`.
        func reach(_ cell: Int, _ d: Int) {
            if d < dist[cell] {
                dist[cell] = d
                if d == level { current.append(cell) } else { next.append(cell) }
            }
        }
        // `next` is always one further than `current`; anything at 0 or 1 starts there.
        for cell in side == .black ? tables.blackSources : tables.whiteSources where cost(cell) < infinity {
            reach(cell, cost(cell))
        }
        for bridge in side == .black ? tables.blackSourceBridges : tables.whiteSourceBridges
        where board[bridge.a] == 0 && board[bridge.b] == 0 && cost(bridge.cell) < infinity {
            reach(bridge.cell, cost(bridge.cell))
        }

        while !current.isEmpty || !next.isEmpty {
            while let cell = current.popLast() {
                if dist[cell] != level { continue }
                for other in tables.neighbours[cell] {
                    let k = cost(other)
                    if k < infinity { reach(other, level + k) }
                }
                for bridge in tables.bridges[cell] where board[bridge.a] == 0 && board[bridge.b] == 0 {
                    let k = cost(bridge.to)
                    if k < infinity { reach(bridge.to, level + k) }
                }
            }
            level += 1
            swap(&current, &next)
            next.removeAll(keepingCapacity: true)
        }

        var best = infinity
        for cell in side == .black ? tables.blackTargets : tables.whiteTargets { best = min(best, dist[cell]) }
        for bridge in side == .black ? tables.blackTargetBridges : tables.whiteTargetBridges
        where board[bridge.a] == 0 && board[bridge.b] == 0 {
            best = min(best, dist[bridge.cell])
        }
        return best
    }

    public func evaluate(_ state: State, for side: Side) -> Int {
        var board = [UInt8](repeating: 0, count: Self.cellCount)
        for cell in state.black.cells { board[cell] = 1 }
        for cell in state.white.cells { board[cell] = 2 }
        let black = min(Self.distance(board, for: .black), 40)
        let white = min(Self.distance(board, for: .white), 40)
        // Stones near the middle reach furthest, which tells apart moves that leave the
        // distances alone. That counts for most in the opening, where it is also what makes
        // a first stone in the middle worth taking. The side to move is a step ahead.
        var middle = 0
        for cell in state.black.cells { middle += Self.tables.centrality[cell] }
        for cell in state.white.cells { middle -= Self.tables.centrality[cell] }
        let stones = state.black.count + state.white.count
        var score = 100 * (white - black) + max(8, 60 - 12 * stones) * middle + (state.toMove == .black ? 30 : -30)
        score = max(-800, min(800, score))
        return side == .black ? score : -score
    }

    // MARK: - Levels

    public func settings(for level: Level) -> LevelSettings {
        switch level {
        case .easy:
            // Sees only its own next stone, and often plays a worse one.
            LevelSettings(limits: SearchLimits(depth: 1, time: .milliseconds(300)), chance: 0.5, margin: 250)
        case .medium:
            LevelSettings(limits: SearchLimits(depth: 2, time: .milliseconds(1000)), chance: 0.08, margin: 50)
        case .hard:
            LevelSettings(limits: SearchLimits(time: hardTime))
        }
    }
}
