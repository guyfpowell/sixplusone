import Foundation

/// No.3 Mancala, played as Kalah: six pits and a store each, four seeds in every pit.
///
/// The 14 holes are numbered 0..<14: black's six pits (0 to 5), black's store (6),
/// white's six pits (7 to 12) and white's store (13). Sowing runs anticlockwise, so up the
/// numbers, skipping the other player's store.
///
/// A move is the pit to sow, 0 to 5, counted from the mover's own first pit.
public struct Mancala: Game {
    public static let pitsPerSide = 6
    public static let seedsPerPit = 4
    public static let holes = 14
    public static let seedCount = 48

    /// What the last move did, for the words under a name. It takes no part in what a
    /// position is, so it is left out of equality.
    public enum Note: Hashable, Codable, Sendable {
        case none
        /// The last seed fell in the mover's store, so they go again.
        case goAgain
        /// The mover took this many seeds, their own last seed included.
        case capture(Int)
    }

    public struct State: Hashable, Codable, Sendable {
        /// Eight bits a hole: holes 0 to 6 here and 7 to 13 in `high`.
        private var low: UInt64
        private var high: UInt64
        public var toMove: Side
        public var note: Note

        public init(toMove: Side = .black) {
            var low: UInt64 = 0
            var high: UInt64 = 0
            for pit in 0..<Mancala.pitsPerSide {
                low |= UInt64(Mancala.seedsPerPit) << UInt64(8 * pit)
                high |= UInt64(Mancala.seedsPerPit) << UInt64(8 * pit)
            }
            self.low = low
            self.high = high
            self.toMove = toMove
            self.note = .none
        }

        /// A position with the given 14 counts.
        public init(counts: [Int], toMove: Side) {
            precondition(counts.count == Mancala.holes)
            low = 0
            high = 0
            self.toMove = toMove
            note = .none
            for (hole, count) in counts.enumerated() { set(hole, count) }
        }

        public static func == (a: State, b: State) -> Bool {
            a.low == b.low && a.high == b.high && a.toMove == b.toMove
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(low)
            hasher.combine(high)
            hasher.combine(toMove)
        }

        @inline(__always)
        public func count(at hole: Int) -> Int {
            hole < 7 ? Int((low >> UInt64(8 * hole)) & 0xFF) : Int((high >> UInt64(8 * (hole - 7))) & 0xFF)
        }

        @inline(__always)
        mutating func set(_ hole: Int, _ value: Int) {
            let value = UInt64(value)
            if hole < 7 {
                let shift = UInt64(8 * hole)
                low = (low & ~(0xFF << shift)) | value << shift
            } else {
                let shift = UInt64(8 * (hole - 7))
                high = (high & ~(0xFF << shift)) | value << shift
            }
        }

        @inline(__always)
        mutating func add(_ hole: Int, _ value: Int) {
            set(hole, count(at: hole) + value)
        }

        /// All 14 counts, in hole order.
        public var counts: [Int] { (0..<Mancala.holes).map { count(at: $0) } }

        /// Seeds in one of a side's pits, 0 to 5.
        public func pit(_ pit: Int, of side: Side) -> Int { count(at: Mancala.hole(pit, of: side)) }

        public func store(of side: Side) -> Int { count(at: Mancala.storeHole(of: side)) }

        /// Seeds still in a side's six pits.
        public func seedsOnSide(of side: Side) -> Int {
            (0..<Mancala.pitsPerSide).reduce(0) { $0 + pit($1, of: side) }
        }
    }

    public typealias Move = Int

    public init() {}

    // MARK: - Layout

    /// The hole for a side's pit, 0 to 5.
    public static func hole(_ pit: Int, of side: Side) -> Int { (side == .black ? 0 : 7) + pit }

    public static func storeHole(of side: Side) -> Int { side == .black ? 6 : 13 }

    /// The pit across the board from this one: a side's pit 0 faces the other side's pit 5.
    public static func opposite(of hole: Int) -> Int { 12 - hole }

    /// The holes a pit's seeds fall in, in order, after `pit` of `side`.
    private static func hole(onRing position: Int, for side: Side) -> Int {
        let own = side == .black ? 0 : 7
        return position <= 6 ? own + position : (7 - own) + position - 7
    }

    // MARK: - Rules

    public func initialState() -> State { State() }

    public func sideToMove(in state: State) -> Side { state.toMove }

    public func legalMoves(in state: State) -> [Int] {
        guard !isOver(state) else { return [] }
        let pits = (0..<Self.pitsPerSide).filter { state.pit($0, of: state.toMove) > 0 }
        // A pit that ends in the store goes first: it is the best to try first in a search.
        let again = pits.filter { ($0 + state.pit($0, of: state.toMove)) % 13 == 6 }
        return again + pits.filter { !again.contains($0) }
    }

    /// One side has no seeds left in its pits. The seeds on the other side have been
    /// swept into its store by then.
    public func isOver(_ state: State) -> Bool {
        state.seedsOnSide(of: .black) == 0 || state.seedsOnSide(of: .white) == 0
    }

    public func applying(_ move: Int, to state: State) -> State {
        play(move, from: state, record: nil)
    }

    /// Every stage of a move, one seed at a time, for a board to show. The last stage is the
    /// position `applying` gives.
    public func frames(of move: Int, from state: State) -> [Frame] {
        var frames: [Frame] = []
        _ = play(move, from: state) { frames.append($0) }
        return frames
    }

    /// One stage of a move.
    public struct Frame: Equatable, Sendable {
        public var counts: [Int]
        /// The hole just emptied, sown into or added to.
        public var touched: Int?
        /// The pit whose seeds are about to be captured.
        public var marked: Int?
    }

    private func play(_ move: Int, from state: State, record: ((Frame) -> Void)?) -> State {
        let side = state.toMove
        var next = state
        let origin = Self.hole(move, of: side)
        var seeds = next.count(at: origin)
        next.set(origin, 0)
        if let record { record(Frame(counts: next.counts, touched: origin, marked: nil)) }

        var position = move
        var landed = origin
        while seeds > 0 {
            position = (position + 1) % 13
            landed = Self.hole(onRing: position, for: side)
            next.add(landed, 1)
            seeds -= 1
            if let record { record(Frame(counts: next.counts, touched: landed, marked: nil)) }
        }

        next.note = .none
        var again = false
        if landed == Self.storeHole(of: side) {
            again = true
            next.note = .goAgain
        } else if position <= 5 && next.count(at: landed) == 1 {
            let across = Self.opposite(of: landed)
            let taken = next.count(at: across)
            if taken > 0 {
                let store = Self.storeHole(of: side)
                if let record { record(Frame(counts: next.counts, touched: landed, marked: across)) }
                next.set(across, 0)
                next.set(landed, 0)
                next.add(store, taken + 1)
                next.note = .capture(taken + 1)
                if let record { record(Frame(counts: next.counts, touched: store, marked: nil)) }
            }
        }

        if isOver(next) {
            // The player with seeds left puts them all in their own store.
            for each in Side.allCases {
                let swept = next.seedsOnSide(of: each)
                guard swept > 0 else { continue }
                for pit in 0..<Self.pitsPerSide { next.set(Self.hole(pit, of: each), 0) }
                next.add(Self.storeHole(of: each), swept)
            }
            if let record { record(Frame(counts: next.counts, touched: nil, marked: nil)) }
        }

        if !again { next.toMove = side.opponent }
        return next
    }

    public func outcome(of state: State) -> Outcome {
        guard isOver(state) else { return .ongoing }
        let black = state.store(of: .black) + state.seedsOnSide(of: .black)
        let white = state.store(of: .white) + state.seedsOnSide(of: .white)
        return black == white ? .draw : .win(black > white ? .black : .white)
    }

    // MARK: - Evaluation

    /// A seed in a store is safe for good.
    private static let storeValue = 100
    /// A seed on your own side is likely to end up yours, but not certain.
    private static let sideValue = 12
    /// A pit that ends in your store, so you go again.
    private static let againValue = 35

    public func evaluate(_ state: State, for side: Side) -> Int {
        var score = Self.storeValue * (state.store(of: .black) - state.store(of: .white))
        score += Self.sideValue * (state.seedsOnSide(of: .black) - state.seedsOnSide(of: .white))
        let mover = state.toMove
        // A pit with exactly the right number of seeds ends in the store.
        let canGoAgain = (0..<Self.pitsPerSide).contains { state.pit($0, of: mover) == 6 - $0 }
        if canGoAgain { score += (mover == .black ? 1 : -1) * Self.againValue }
        return side == .black ? score : -score
    }

    // MARK: - Levels

    public func settings(for level: Level) -> LevelSettings {
        switch level {
        case .easy:
            // Looks one move ahead and often plays something a little worse.
            LevelSettings(limits: SearchLimits(depth: 1, time: .milliseconds(300)), chance: 0.5, margin: 250)
        case .medium:
            LevelSettings(limits: SearchLimits(depth: 6, time: .milliseconds(1000)), chance: 0.08, margin: 40)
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
