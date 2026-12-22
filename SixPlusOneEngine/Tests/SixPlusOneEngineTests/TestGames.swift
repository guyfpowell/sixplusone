import SixPlusOneEngine

/// Nim: take any number from one heap. Whoever takes the last counter wins.
/// With `bonusForEmptying`, emptying a heap gives another turn.
struct Nim: Game {
    struct State: Hashable, Codable, Sendable {
        var heaps: [Int]
        var side: Side = .black
    }

    struct Move: Hashable, Codable, Sendable {
        var heap: Int
        var count: Int
    }

    var heaps: [Int] = [3, 4, 5]
    var bonusForEmptying = false
    var method: SearchMethod = .alphaBeta

    var searchMethod: SearchMethod { method }

    func initialState() -> State { State(heaps: heaps) }
    func sideToMove(in state: State) -> Side { state.side }

    func legalMoves(in state: State) -> [Move] {
        state.heaps.indices.flatMap { heap in
            (0..<state.heaps[heap]).map { Move(heap: heap, count: $0 + 1) }
        }
    }

    func applying(_ move: Move, to state: State) -> State {
        var next = state
        next.heaps[move.heap] -= move.count
        let finished = next.heaps.allSatisfy { $0 == 0 }
        // Once finished, the side to move is the loser.
        let again = bonusForEmptying && next.heaps[move.heap] == 0 && !finished
        if !again { next.side = state.side.opponent }
        return next
    }

    func outcome(of state: State) -> Outcome {
        state.heaps.allSatisfy { $0 == 0 } ? .win(state.side.opponent) : .ongoing
    }

    func evaluate(_ state: State, for side: Side) -> Int { 0 }
}

struct NoughtsAndCrosses: Game {
    struct State: Hashable, Codable, Sendable {
        var cells: [Side?] = Array(repeating: nil, count: 9)
        var side: Side = .black
    }

    var method: SearchMethod = .alphaBeta
    var searchMethod: SearchMethod { method }

    private static let lines = [
        [0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6],
    ]

    func initialState() -> State { State() }
    func sideToMove(in state: State) -> Side { state.side }

    func legalMoves(in state: State) -> [Int] {
        outcome(of: state) == .ongoing ? state.cells.indices.filter { state.cells[$0] == nil } : []
    }

    func applying(_ move: Int, to state: State) -> State {
        var next = state
        next.cells[move] = state.side
        next.side = state.side.opponent
        return next
    }

    func outcome(of state: State) -> Outcome {
        for line in Self.lines {
            if let side = state.cells[line[0]], state.cells[line[1]] == side, state.cells[line[2]] == side {
                return .win(side)
            }
        }
        return state.cells.contains(nil) ? .ongoing : .draw
    }

    func evaluate(_ state: State, for side: Side) -> Int {
        Self.lines.reduce(0) { total, line in
            let marks = line.compactMap { state.cells[$0] }
            if marks.isEmpty || Set(marks).count > 1 { return total }
            return total + (marks[0] == side ? marks.count : -marks.count)
        }
    }

    /// A board from a string such as "XX. OO. ...", where X is black.
    func state(_ picture: String, toMove side: Side = .black) -> State {
        let marks = picture.filter { $0 != " " }
        return State(cells: marks.map { $0 == "X" ? .black : $0 == "O" ? .white : nil }, side: side)
    }
}

/// An endless game, for stopping searches.
struct Endless: Game {
    var method: SearchMethod = .alphaBeta
    var searchMethod: SearchMethod { method }
    var value = 0

    func initialState() -> Int { 0 }
    func sideToMove(in state: Int) -> Side { .black }
    func legalMoves(in state: Int) -> [Int] { [1, 2, 3, 4] }
    func applying(_ move: Int, to state: Int) -> Int { state &* 5 &+ move }
    func outcome(of state: Int) -> Outcome { .ongoing }
    func evaluate(_ state: Int, for side: Side) -> Int { value }
    /// No limit of any kind, so that only cancelling stops it.
    func settings(for level: Level) -> LevelSettings { LevelSettings(limits: SearchLimits(nodes: .max)) }
}

/// Plain minimax with no pruning: the truth the real searches are checked against.
func solve<G: Game>(_ game: G, _ state: G.State, memo: inout [G.State: Int]) -> Int {
    if let known = memo[state] { return known }
    let side = game.sideToMove(in: state)
    let value: Int
    switch game.outcome(of: state) {
    case .win(let winner): value = winner == side ? 1 : -1
    case .draw: value = 0
    case .ongoing:
        value = game.legalMoves(in: state).map { move in
            let child = game.applying(move, to: state)
            let score = solve(game, child, memo: &memo)
            return game.sideToMove(in: child) == side ? score : -score
        }.max()!
    }
    memo[state] = value
    return value
}

/// Every position reachable from the start.
func allStates<G: Game>(_ game: G) -> [G.State] {
    var seen: Set<G.State> = [game.initialState()]
    var order = [game.initialState()]
    var next = 0
    while next < order.count {
        for move in game.legalMoves(in: order[next]) {
            let child = game.applying(move, to: order[next])
            if seen.insert(child).inserted { order.append(child) }
        }
        next += 1
    }
    return order
}
