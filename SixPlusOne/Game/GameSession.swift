import Foundation
import Observation
import SixPlusOneEngine

/// How a finished game ended.
struct GameEnd: Equatable {
    /// Nil for a draw.
    let winner: Seat?
    let resigned: Bool
}

/// One game in progress: whose turn it is, undo, resigning, saving and the computer.
///
/// `State(initialValue:)` may build this more than once, so creating one writes
/// nothing: `begin()` does that.
@Observable
final class GameSession<Rules: SixPlusOneEngine.Game> {
    /// Chooses the computer's move away from the main actor.
    typealias Think = @Sendable (Rules.State, UInt64) async throws -> Rules.Move?

    let edition: Int
    let rules: Rules
    let opponents: Opponents
    let isTable: Bool
    /// A free game is never saved, and is used up when it finishes.
    private(set) var isFreeTry: Bool

    private(set) var blackSeat: Seat
    private(set) var state: Rules.State
    private(set) var lastMove: Rules.Move?
    private(set) var end: GameEnd?
    private(set) var isThinking = false
    private(set) var isPaused = false

    private struct Step {
        let state: Rules.State
        let lastMove: Rules.Move?
        let mover: Seat
    }

    /// The one move that can be taken back. In solo it is always yours: taking it
    /// back takes the computer's reply with it.
    private var previous: Step?

    @ObservationIgnored private(set) var thinking: Task<Void, Never>?
    @ObservationIgnored private let library: Library
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let think: Think
    @ObservationIgnored private let seed: () -> UInt64
    @ObservationIgnored private let feedback: any Feedback
    @ObservationIgnored private var isResumed: Bool
    @ObservationIgnored private var hasBegun = false

    init(
        edition: Int,
        rules: Rules,
        request: LaunchRequest,
        library: Library,
        settings: AppSettings = AppSettings(),
        think: Think? = nil,
        feedback: (any Feedback)? = nil,
        seed: @escaping () -> UInt64 = { UInt64.random(in: .min ... .max) }
    ) {
        self.edition = edition
        self.rules = rules
        self.library = library
        self.settings = settings
        self.seed = seed
        self.feedback = feedback ?? SystemFeedback(settings: settings)
        isFreeTry = request.isFreeTry && request.resume == nil
        self.think = think ?? Self.computer(rules: rules, opponents: request.opponents)

        if let saved = request.resume, let state = try? JSONDecoder().decode(Rules.State.self, from: saved.state) {
            opponents = saved.opponents
            isTable = saved.isTable
            blackSeat = saved.blackSeat
            self.state = state
            isResumed = true
        } else {
            opponents = request.opponents
            isTable = request.isTable && !request.opponents.isSolo
            blackSeat = library.blackSeat(edition: edition, opponents: request.opponents,
                                          firstMove: settings.firstMove)
            state = rules.initialState()
            isResumed = false
        }
    }

    /// The computer at the chosen level, taking long enough for its move to be followed.
    private static func computer(rules: Rules, opponents: Opponents) -> Think {
        guard case .solo(let level) = opponents else { return { _, _ in nil } }
        let player = ComputerPlayer(game: rules, level: level)
        return { state, seed in
            async let pause: Void = Task.sleep(for: .milliseconds(700))
            let result = try await player.think(about: state, seed: seed)
            try await pause
            return result?.move
        }
    }

    // MARK: - Whose turn

    func seat(of side: Side) -> Seat {
        side == .black ? blackSeat : blackSeat.other
    }

    func side(of seat: Seat) -> Side {
        seat == blackSeat ? .black : .white
    }

    var seatToMove: Seat { seat(of: rules.sideToMove(in: state)) }

    var isComputerTurn: Bool { opponents.isSolo && end == nil && seatToMove == .far }

    var isInteractive: Bool { end == nil && !isPaused && !isComputerTurn }

    // MARK: - Actions

    /// Call once the game is on screen.
    func begin() {
        guard !hasBegun else { return }
        hasBegun = true
        // Starting a new game discards the saved one, which never counts.
        if !isResumed { library.discardSavedGame(edition: edition, opponents: opponents) }
        finishIfOver()
        advance()
    }

    /// A move made on the board.
    func play(_ move: Rules.Move) {
        guard isInteractive, rules.legalMoves(in: state).contains(move) else { return }
        apply(move)
    }

    /// Two players: one move, by whoever just made it, until the other player moves.
    /// Solo, on Easy and Medium: your last move and the reply to it, until you move again.
    func canUndo(_ seat: Seat) -> Bool {
        guard end == nil, previous?.mover == seat else { return false }
        if case .solo(let level) = opponents { return seat == .near && level != .hard }
        return true
    }

    func undo() {
        guard let step = previous, canUndo(step.mover) else { return }
        stopThinking()
        state = step.state
        lastMove = step.lastMove
        previous = nil
    }

    /// The player to move gives up. In solo it is always You.
    var resigningSeat: Seat { opponents.isSolo ? .near : seatToMove }

    func resign() {
        guard end == nil else { return }
        finish(GameEnd(winner: resigningSeat.other, resigned: true))
    }

    /// Stops the computer while the menu or the rules are up.
    func pause() {
        isPaused = true
        stopThinking()
    }

    func resume() {
        isPaused = false
        advance()
    }

    /// Puts the game by to carry on later.
    func save() {
        stopThinking()
        guard end == nil, !isFreeTry, let data = try? JSONEncoder().encode(state) else { return }
        library.saveGame(edition: edition, opponents: opponents, blackSeat: blackSeat,
                         isTable: isTable, state: data)
    }

    /// The same seats again, with the first move passed on.
    func rematch() {
        stopThinking()
        blackSeat = library.blackSeat(edition: edition, opponents: opponents, firstMove: settings.firstMove)
        state = rules.initialState()
        lastMove = nil
        previous = nil
        end = nil
        isPaused = false
        isResumed = false
        // A rematch is only offered once the edition is owned.
        isFreeTry = false
        library.discardSavedGame(edition: edition, opponents: opponents)
        advance()
    }

    func stopThinking() {
        thinking?.cancel()
        thinking = nil
        isThinking = false
    }

    // MARK: - Internals

    private func apply(_ move: Rules.Move) {
        // The computer's moves leave your way back in place.
        if !(opponents.isSolo && seatToMove == .far) {
            previous = Step(state: state, lastMove: lastMove, mover: seatToMove)
        }
        state = rules.applying(move, to: state)
        lastMove = move
        finishIfOver()
        if end == nil { feedback.played() }
        advance()
    }

    private func finishIfOver() {
        switch rules.outcome(of: state) {
        case .ongoing: return
        case .win(let side): finish(GameEnd(winner: seat(of: side), resigned: false))
        case .draw: finish(GameEnd(winner: nil, resigned: false))
        }
    }

    private func finish(_ result: GameEnd) {
        stopThinking()
        end = result
        previous = nil
        library.record(edition: edition, opponents: opponents, blackSeat: blackSeat,
                       winner: result.winner, resigned: result.resigned)
        library.discardSavedGame(edition: edition, opponents: opponents)
        if isFreeTry { library.markFreeGameUsed(edition) }
        if result.winner != nil { feedback.won() } else if !result.resigned { feedback.played() }
    }

    private func advance() {
        guard isComputerTurn, !isPaused, thinking == nil else { return }
        isThinking = true
        let think = think
        let position = state
        let seed = seed()
        thinking = Task { [weak self] in
            let move = try? await think(position, seed)
            // Undo, leaving or the menu will have cancelled this.
            guard !Task.isCancelled, let self else { return }
            thinking = nil
            isThinking = false
            if let move, state == position { apply(move) }
        }
    }

    // MARK: - Result

    func result(info: EditionInfo, drawReason: String?) -> ResultSummary? {
        guard let end else { return nil }
        switch opponents {
        case .pair(let near, let far):
            return ResultSummary(edition: info.title, end: end,
                                 rivalry: library.rivalry(near, far), drawReason: drawReason)
        case .solo(let level):
            return ResultSummary(edition: info.title, end: end,
                                 level: level, record: library.soloRecord(level))
        }
    }

    // MARK: - Free games

    func access(ownsAll: Bool) -> Access {
        library.access(ownsAll: ownsAll)
    }

    /// Keeps this edition as the One, once its free game is over.
    func keepAsOne() {
        library.keepAsOne(edition)
    }

    var matchTitle: String {
        "\(opponents.name(.near)) v \(opponents.name(.far))"
    }
}
