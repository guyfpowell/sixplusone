import SixPlusOneEngine
import SwiftUI

/// No.3 Mancala, in brass.
struct MancalaEdition: GameEdition {
    let info = EditionInfo.all()[2]
    let rules = Mancala()

    var boardRatio: CGFloat { MancalaGeometry.ratio }
    var playersSitAtLongSides: Bool { true }
    /// A last sowing and a sweep take a few seconds to play out.
    var resultDelay: Duration { .seconds(2.4) }

    func status(for side: Side, in state: Mancala.State) -> String? {
        switch rules.outcome(of: state) {
        case .win(let winner): return winner == side ? "Most seeds." : nil
        case .draw: return nil
        case .ongoing: break
        }
        // What the last move did belongs to whoever made it, as in the screens: after a
        // capture it is the other player's turn, and only the capture is shown.
        switch state.note {
        case .capture(let seeds):
            return side == state.toMove.opponent ? "Capture. \(seeds) seeds to your store." : nil
        case .goAgain:
            return side == state.toMove ? "Last seed in your store. Go again." : nil
        case .none:
            return state.toMove == side ? "Your move." : nil
        }
    }

    func drawReason(in state: Mancala.State) -> String? { "24 seeds each." }

    func board(_ context: BoardContext<Mancala>) -> some View {
        MancalaBoard(rules: rules, context: context)
    }
}

// MARK: - Sowing, one seed at a time

/// What the board is showing, which runs behind the game while a move is played out seed
/// by seed. The game itself has already moved on.
@Observable
final class SowingShow {
    private(set) var counts: [Int]
    /// The holes the last move sowed into.
    private(set) var path: Set<Int> = []
    /// Where its last seed fell.
    private(set) var landing: Int?
    /// The pit whose seeds are about to be captured.
    private(set) var marked: Int?
    private(set) var isBusy = false

    @ObservationIgnored private var settled: Mancala.State
    @ObservationIgnored private var queue: [[Mancala.Frame]] = []
    @ObservationIgnored private var task: Task<Void, Never>?

    init(_ state: Mancala.State) {
        counts = state.counts
        settled = state
    }

    /// The game is now at `state`. If `move` took it there from where the board was, play that
    /// move out; otherwise (undo, a new game, a resumed one) jump straight to it.
    func follow(_ state: Mancala.State, by move: Int?, rules: Mancala) {
        guard state != settled else { return }
        if let move, rules.legalMoves(in: settled).contains(move), rules.applying(move, to: settled) == state {
            queue.append(rules.frames(of: move, from: settled))
            settled = state
            run()
        } else {
            jump(to: state)
        }
    }

    func jump(to state: Mancala.State) {
        task?.cancel()
        task = nil
        queue = []
        settled = state
        counts = state.counts
        path = []
        landing = nil
        marked = nil
        isBusy = false
    }

    /// Stops playing and shows where the game has got to.
    func finish() {
        jump(to: settled)
    }

    private func run() {
        guard task == nil else { return }
        isBusy = true
        task = Task { [weak self] in
            while let self, !queue.isEmpty {
                let frames = queue.removeFirst()
                for (index, frame) in frames.enumerated() {
                    present(frame, isFirst: index == 0)
                    try? await Task.sleep(for: dwell(frame, isFirst: index == 0))
                    if Task.isCancelled { return }
                }
            }
            guard let self, !Task.isCancelled else { return }
            task = nil
            isBusy = false
        }
    }

    private func present(_ frame: Mancala.Frame, isFirst: Bool) {
        if isFirst {
            path = []
            landing = nil
        } else if let touched = frame.touched {
            path.insert(touched)
            landing = touched
        }
        marked = frame.marked
        withAnimation(.easeOut(duration: 0.12)) { counts = frame.counts }
    }

    /// How long a stage stays up before the next.
    private func dwell(_ frame: Mancala.Frame, isFirst: Bool) -> Duration {
        if frame.marked != nil { return .milliseconds(750) }
        if isFirst { return .milliseconds(240) }
        return .milliseconds(frame.touched == nil ? 320 : 210)
    }
}

// MARK: - Board

struct MancalaBoard: View {
    let rules: Mancala
    let context: BoardContext<Mancala>

    @State private var show: SowingShow

    init(rules: Mancala, context: BoardContext<Mancala>) {
        self.rules = rules
        self.context = context
        _show = State(initialValue: SowingShow(context.state))
    }

    var body: some View {
        GeometryReader { proxy in
            // Worked out standing up; a screen held across turns the board a quarter.
            let space = context.isVertical ? proxy.size : CGSize(width: proxy.size.height, height: proxy.size.width)
            let geometry = MancalaGeometry(fitting: space)
            ZStack(alignment: .topLeading) {
                BoardSurface(material: .brass,
                             outline: RoundedRectangle(cornerRadius: geometry.cornerRadius))
                    .frame(width: geometry.width, height: geometry.height)
                ForEach(0 ..< Mancala.holes, id: \.self) { hole in
                    HoleView(isStore: isStore(hole))
                        .frame(width: size(of: hole, geometry).width, height: size(of: hole, geometry).height)
                        .position(center(of: hole, geometry))
                }
                seeds(geometry)
                rings(geometry)
                numbers(geometry)
                taps(geometry)
            }
            .frame(width: geometry.width, height: geometry.height, alignment: .topLeading)
            .rotationEffect(.degrees(context.isVertical ? 0 : 90))
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .onChange(of: context.state) { _, state in
            show.follow(state, by: context.lastMove, rules: rules)
        }
        .onDisappear { show.finish() }
    }

    // MARK: Which hole is where

    /// The player whose pits run up the right-hand column.
    private var nearSide: Side { context.blackSeat == .near ? .black : .white }

    private func side(of hole: Int) -> Side { hole < 7 ? .black : .white }
    private func isStore(_ hole: Int) -> Bool { hole % 7 == 6 }

    private func center(of hole: Int, _ geometry: MancalaGeometry) -> CGPoint {
        let isNear = side(of: hole) == nearSide
        return isStore(hole)
            ? geometry.storeCenter(isNear: isNear)
            : geometry.pitCenter(isNear: isNear, pit: hole % 7)
    }

    private func size(of hole: Int, _ geometry: MancalaGeometry) -> CGSize {
        isStore(hole) ? geometry.storeSize : CGSize(width: geometry.pitDiameter, height: geometry.pitDiameter)
    }

    /// The winner, once the last seeds have settled.
    private var winner: Side? {
        guard !show.isBusy, case .win(let side) = rules.outcome(of: context.state) else { return nil }
        return side
    }

    // MARK: Drawing

    private func seeds(_ geometry: MancalaGeometry) -> some View {
        ForEach(0 ..< Mancala.holes, id: \.self) { hole in
            let count = show.counts[hole]
            let owner = side(of: hole)
            Group {
                if isStore(hole) {
                    let layout = geometry.storeSeeds(count, isNear: owner == nearSide)
                    ForEach(0 ..< count, id: \.self) { k in
                        SeedView(tone: k % 3)
                            .frame(width: layout.diameter, height: layout.diameter)
                            .position(layout.points[k])
                            .transition(.scale.combined(with: .opacity))
                    }
                } else {
                    let layout = geometry.pitSeeds(count)
                    let middle = center(of: hole, geometry)
                    ForEach(0 ..< count, id: \.self) { k in
                        SeedView(tone: (k + hole) % 3)
                            .frame(width: layout.diameter, height: layout.diameter)
                            .position(x: middle.x + layout.offsets[k].width, y: middle.y + layout.offsets[k].height)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            }
            .dimmedWhenWon(winner != nil && winner != owner)
        }
    }

    /// The last move: thin rings round where seeds fell and a heavier one where the last fell,
    /// and in red the pit about to be taken. Once the game is won, the winner's store.
    private func rings(_ geometry: MancalaGeometry) -> some View {
        let unit = geometry.width
        return ForEach(0 ..< Mancala.holes, id: \.self) { hole in
            let isLanding = show.landing == hole
            let isWinning = winner != nil && hole == Mancala.storeHole(of: winner!)
            let isMarked = show.marked == hole
            let isSown = show.path.contains(hole) && winner == nil
            if isMarked || isLanding && winner == nil || isSown || isWinning {
                Ring(isStore: isStore(hole))
                    .stroke(isMarked ? Color(uiColor: UIColor(hex: 0xA42818)) : Theme.bone,
                            lineWidth: unit * (isMarked || isLanding || isWinning ? 0.012 : 0.006))
                    .opacity(isMarked || isLanding || isWinning ? 1 : 0.55)
                    .frame(width: size(of: hole, geometry).width + unit * 0.02,
                           height: size(of: hole, geometry).height + unit * 0.02)
                    .position(center(of: hole, geometry))
                    .allowsHitTesting(false)
            }
        }
    }

    private func numbers(_ geometry: MancalaGeometry) -> some View {
        ForEach(0 ..< Mancala.holes, id: \.self) { hole in
            let owner = side(of: hole)
            let isNear = owner == nearSide
            let point = isStore(hole)
                ? geometry.storeLabelCenter(isNear: isNear)
                : geometry.pitLabelCenter(isNear: isNear, pit: hole % 7)
            Text("\(show.counts[hole])")
                .font(Typeface.font(geometry.width * (isStore(hole) ? 0.1 : 0.05), isStore(hole) ? .semibold : .medium))
                .foregroundStyle(Theme.ink.opacity(0.85))
                .rotationEffect(.degrees(labelAngle(isNear: isNear)))
                .position(point)
                .dimmedWhenWon(winner != nil && winner != owner)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// Counts face the player they belong to when two sit across the table, and are upright
    /// otherwise. They are turned along with the board, so this is worked back from the screen.
    private func labelAngle(isNear: Bool) -> Double {
        let onScreen: Double
        if context.isTable {
            onScreen = context.isVertical ? (isNear ? -90 : 90) : (isNear ? 0 : 180)
        } else {
            onScreen = 0
        }
        return onScreen - (context.isVertical ? 0 : 90)
    }

    /// A tap on one of your pits sows it.
    private func taps(_ geometry: MancalaGeometry) -> some View {
        let mover = rules.sideToMove(in: context.state)
        let isNear = mover == nearSide
        let canPlay = context.isInteractive && !show.isBusy
        return ForEach(0 ..< Mancala.pitsPerSide, id: \.self) { pit in
            let seeds = context.state.pit(pit, of: mover)
            let cell = geometry.pitCell(isNear: isNear, pit: pit)
            if canPlay && seeds > 0 {
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: cell.width, height: cell.height)
                    .onTapGesture { context.play(pit) }
                    .position(x: cell.midX, y: cell.midY)
                    .accessibilityElement()
                    .accessibilityLabel("Pit \(pit + 1), \(seeds) \(seeds == 1 ? "seed" : "seeds")")
                    .accessibilityAddTraits(.isButton)
            }
        }
    }
}

// MARK: - Parts

private struct Ring: Shape {
    let isStore: Bool

    func path(in rect: CGRect) -> Path {
        isStore ? Capsule().path(in: rect) : Circle().path(in: rect)
    }
}

/// A pit or a store cut into the brass: its far edge in shadow, its near edge in light.
private struct HoleView: View {
    let isStore: Bool

    var body: some View {
        GeometryReader { proxy in
            let line = max(1, min(proxy.size.width, proxy.size.height) * 0.025)
            let rim = LinearGradient(colors: [.black.opacity(0.35), .clear, .white.opacity(0.4)],
                                     startPoint: .top, endPoint: .bottom)
            if isStore {
                Capsule().fill(Color.black.opacity(0.16)).overlay { Capsule().strokeBorder(rim, lineWidth: line) }
            } else {
                Circle().fill(Color.black.opacity(0.16)).overlay { Circle().strokeBorder(rim, lineWidth: line) }
            }
        }
    }
}

/// A seed: dark, grey or pale, as in the screens.
private struct SeedView: View {
    let tone: Int

    private var fill: Color {
        switch tone {
        case 0: Color(uiColor: UIColor(hex: 0x2B2B30))
        case 1: Color(uiColor: UIColor(hex: 0xB4B4B4))
        default: Theme.bone
        }
    }

    var body: some View {
        Circle()
            .fill(fill)
            .shadow(color: .black.opacity(0.35), radius: 1.2, y: 1)
    }
}
