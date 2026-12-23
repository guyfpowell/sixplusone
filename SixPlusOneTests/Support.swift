import Foundation
import SixPlusOneEngine
import SwiftData
@testable import SixPlusOne

/// An empty store and a clock that moves a second each time it is read.
struct TestLibrary {
    let container: ModelContainer
    let library: Library

    init() throws {
        let container = try Store.inMemory()
        self.container = container
        var time = Date(timeIntervalSince1970: 1_000_000)
        // Its own defaults, so that no test sees another's last pair.
        let defaults = UserDefaults(suiteName: "SixPlusOneTests.\(UUID().uuidString)") ?? .standard
        library = Library(context: ModelContext(container), now: {
            time += 1
            return time
        }, defaults: defaults)
    }

    func players(_ names: String...) throws -> [PlayerRef] {
        try names.map { try library.addPlayer($0) }
    }

    /// A player arriving from another device, which the name check never saw.
    @discardableResult
    func synced(_ name: String, addedAt seconds: TimeInterval, id: UUID = UUID()) throws -> PlayerRef {
        library.context.insert(Player(id: id, name: name, createdAt: Date(timeIntervalSince1970: seconds)))
        try library.context.save()
        return PlayerRef(id: id, name: name)
    }

    /// Records a game between two players, `winner` being nil for a draw.
    func game(_ near: PlayerRef, _ far: PlayerRef, winner: PlayerRef?, edition: Int = 1, black: Seat = .near) {
        library.record(edition: edition, opponents: .pair(near: near, far: far), blackSeat: black,
                       winner: winner.map { $0 == near ? .near : .far }, resigned: false)
    }

    func soloGame(_ level: Level, winner: Seat?, black: Seat = .near, edition: Int = 1) {
        library.record(edition: edition, opponents: .solo(level), blackSeat: black, winner: winner, resigned: false)
    }
}

/// Take one, two or three from a pile; taking the last wins. Taking exactly three
/// gives another turn. From `quiet` onwards an empty pile is a draw.
struct Pile: SixPlusOneEngine.Game {
    struct State: Hashable, Codable, Sendable {
        var left: Int
        var side: Side = .black
    }

    var start = 12
    var quiet = false

    func initialState() -> State { State(left: start) }
    func sideToMove(in state: State) -> Side { state.side }

    func legalMoves(in state: State) -> [Int] {
        [1, 2, 3].filter { $0 <= state.left }
    }

    func applying(_ move: Int, to state: State) -> State {
        let again = move == 3 && state.left > 3
        return State(left: state.left - move, side: again ? state.side : state.side.opponent)
    }

    func outcome(of state: State) -> Outcome {
        guard state.left == 0 else { return .ongoing }
        return quiet ? .draw : .win(state.side.opponent)
    }

    func evaluate(_ state: State, for side: Side) -> Int { 0 }
}
