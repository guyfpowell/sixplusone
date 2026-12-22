import SixPlusOneEngine
import SwiftUI

/// No.5 Nine Men's Morris, on slate.
struct NineMensMorrisEdition: GameEdition {
    let info = EditionInfo.all()[4]
    let rules = NineMensMorris()

    var boardRatio: CGFloat { MorrisGeometry.ratio }

    func status(for side: Side, in state: NineMensMorris.State) -> String? {
        status(for: side, in: state, opponent: "Your opponent")
    }

    func status(for side: Side, in state: NineMensMorris.State, opponent: String) -> String? {
        switch rules.outcome(of: state) {
        case .win(let winner):
            guard winner == side else { return nil }
            return state.total(of: side.opponent) < 3 ? "\(opponent) is down to two pieces." : "\(opponent) has no move."
        case .draw:
            return nil
        case .ongoing:
            guard rules.sideToMove(in: state) == side else { return nil }
            switch NineMensMorris.phase(of: state) {
            case .placing: return "Your move."
            case .sliding: return "Move a piece."
            case .flying: return "Your move. You can fly."
            case .removing: return "Mill. Take one of \(opponent)'s pieces."
            }
        }
    }

    /// Pieces still to place, then, once down to three, how few are left.
    func detail(for side: Side, in state: NineMensMorris.State) -> String? {
        let inHand = state.toPlace(of: side)
        if inHand > 0 { return "\(inHand) to place" }
        let onBoard = state.pieces(of: side).nonzeroBitCount
        return onBoard == 3 ? "3 pieces" : nil
    }

    func drawReason(in state: NineMensMorris.State) -> String? {
        "Fifty moves each without a mill."
    }

    func board(_ context: BoardContext<NineMensMorris>) -> some View {
        MorrisBoard(rules: rules, context: context)
    }
}

/// Keeps track of which piece is which as the game goes on, so that a piece that moves
/// slides across the board and does not fade out in one place and in at another.
final class PieceTracker {
    private var last: NineMensMorris.State
    private var ids: [Int: Int] = [:]
    private var next = 0

    init(_ state: NineMensMorris.State) {
        last = state
        for point in NineMensMorris.points(in: state.black | state.white) {
            ids[point] = next
            next += 1
        }
    }

    /// The identity of the piece on each occupied point.
    func ids(for state: NineMensMorris.State) -> [Int: Int] {
        if state == last && state.note == last.note { return ids }
        var fresh: [Int: Int] = [:]
        let note = state.note
        for point in NineMensMorris.points(in: state.black | state.white) {
            if let old = ids[point], last.piece(at: point) == state.piece(at: point) {
                fresh[point] = old
            } else if point == note.to, let from = note.from, let old = ids[from],
                      last.piece(at: from) == state.piece(at: point) {
                // The piece that has just moved here.
                fresh[point] = old
            } else {
                fresh[point] = next
                next += 1
            }
        }
        ids = fresh
        last = state
        return fresh
    }
}

struct MorrisBoard: View {
    let rules: NineMensMorris
    let context: BoardContext<NineMensMorris>

    /// The piece lifted, to be moved.
    @State private var selected: Int?
    @State private var tracker: PieceTracker

    init(rules: NineMensMorris, context: BoardContext<NineMensMorris>) {
        self.rules = rules
        self.context = context
        _tracker = State(initialValue: PieceTracker(context.state))
    }

    private static let red = Color(uiColor: UIColor(hex: 0xA42818))

    private struct Piece: Identifiable {
        let id: Int
        let point: Int
        let side: Side
    }

    private var state: NineMensMorris.State { context.state }

    private var winner: Side? {
        if case .win(let side) = rules.outcome(of: state) { side } else { nil }
    }

    /// Whether a tap can do anything: it is a person's turn and the game is on.
    private var isLive: Bool { context.isInteractive && rules.outcome(of: state) == .ongoing }

    private var phase: NineMensMorris.Phase { NineMensMorris.phase(of: state) }

    /// The lifted piece, if it can still be moved.
    private var lifted: Int? {
        guard isLive, let selected,
              NineMensMorris.destinations(from: selected, in: state) != 0 else { return nil }
        return selected
    }

    /// Points a piece may go to: where the lifted piece can land, or everywhere once flying.
    private var targets: UInt32 {
        guard isLive else { return 0 }
        if let lifted { return NineMensMorris.destinations(from: lifted, in: state) }
        return phase == .flying ? state.emptyPoints : 0
    }

    /// The pieces that may be taken after a mill.
    private var takeable: UInt32 {
        isLive && phase == .removing ? NineMensMorris.removable(in: state) : 0
    }

    var body: some View {
        GeometryReader { proxy in
            let geometry = MorrisGeometry(fitting: proxy.size)
            let ids = tracker.ids(for: state)
            let pieces = ids.compactMap { point, id in
                state.piece(at: point).map { Piece(id: id, point: point, side: $0) }
            }.sorted { $0.id < $1.id }

            ZStack(alignment: .topLeading) {
                BoardSurface(material: .slate,
                             outline: RoundedRectangle(cornerRadius: geometry.cornerRadius))
                lines(geometry)
                points(geometry)
                trail(geometry)
                targetRings(geometry)
                ForEach(pieces) { piece in
                    pieceView(piece, geometry)
                }
                taps(geometry)
            }
            .frame(width: geometry.side, height: geometry.side, alignment: .topLeading)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            // Pieces arrive, slide and leave rather than jump.
            .animation(.easeInOut(duration: 0.3), value: state)
        }
        .onChange(of: state) { selected = nil }
        .onChange(of: context.isInteractive) { selected = nil }
    }

    // MARK: - Drawing

    private func lines(_ geometry: MorrisGeometry) -> some View {
        Path { path in
            for line in geometry.lines {
                path.move(to: line.from)
                path.addLine(to: line.to)
            }
        }
        .stroke(Theme.bone.opacity(0.9), style: StrokeStyle(
            lineWidth: max(1, geometry.cell * MorrisGeometry.lineWidth), lineCap: .round))
    }

    /// A small dot on every point, whatever stands on it.
    private func points(_ geometry: MorrisGeometry) -> some View {
        let size = geometry.cell * MorrisGeometry.dotSize
        return ForEach(0 ..< NineMensMorris.pointCount, id: \.self) { point in
            Circle()
                .fill(Theme.bone)
                .frame(width: size, height: size)
                .position(geometry.center(of: point))
        }
        .allowsHitTesting(false)
    }

    /// Where the last piece came from, and where a piece was taken.
    @ViewBuilder private func trail(_ geometry: MorrisGeometry) -> some View {
        let note = state.note
        let width = geometry.cell * 0.025
        if let from = note.from, state.piece(at: from) == nil {
            Circle()
                .strokeBorder(Theme.bone.opacity(0.5), lineWidth: width)
                .frame(width: geometry.cell * 0.36, height: geometry.cell * 0.36)
                .position(geometry.center(of: from))
                .allowsHitTesting(false)
        }
        if let removed = note.removed, state.piece(at: removed) == nil {
            Circle()
                .strokeBorder(Self.red.opacity(0.75), lineWidth: width * 1.4)
                .frame(width: geometry.cell * 0.42, height: geometry.cell * 0.42)
                .position(geometry.center(of: removed))
                .allowsHitTesting(false)
        }
    }

    private func targetRings(_ geometry: MorrisGeometry) -> some View {
        let size = geometry.cell * MorrisGeometry.targetSize
        return ForEach(NineMensMorris.points(in: targets), id: \.self) { point in
            Circle()
                .strokeBorder(Theme.bone.opacity(0.9), lineWidth: max(1.5, geometry.cell * 0.032))
                .frame(width: size, height: size)
                .position(geometry.center(of: point))
                .transition(.opacity)
                .allowsHitTesting(false)
        }
    }

    private func pieceView(_ piece: Piece, _ geometry: MorrisGeometry) -> some View {
        let size = geometry.cell * MorrisGeometry.pieceSize
        return PieceView(side: piece.side)
            .frame(width: size, height: size)
            // Everything the loser holds fades, but the last move stays marked.
            .dimmedWhenWon(winner != nil && winner != piece.side)
            .overlay { rings(piece.point, geometry) }
            .liftedPiece(lifted == piece.point)
            .position(geometry.center(of: piece.point))
            .transition(.scale(scale: 0.5).combined(with: .opacity))
            .accessibilityElement()
            .accessibilityLabel("\(MorrisGeometry.name(of: piece.point)), \(piece.side == .black ? "black" : "white") piece")
    }

    /// A mill is ringed, the piece just moved is ringed, and the pieces that may be taken are red.
    @ViewBuilder private func rings(_ point: Int, _ geometry: MorrisGeometry) -> some View {
        let width = geometry.cell * 0.05
        let bit = NineMensMorris.bit(point)
        let marked = state.mustRemove ? state.note.mill & bit != 0 : state.note.to == point
        ZStack {
            if marked {
                Circle()
                    .strokeBorder(Theme.bone, lineWidth: width)
                    .padding(-geometry.cell * 0.075)
            }
            if takeable & bit != 0 {
                Circle()
                    .strokeBorder(Self.red, lineWidth: width)
                    .padding(-geometry.cell * 0.045)
            }
        }
    }

    // MARK: - Taps

    private func taps(_ geometry: MorrisGeometry) -> some View {
        ForEach(0 ..< NineMensMorris.pointCount, id: \.self) { point in
            let area = geometry.tapArea(of: point)
            let action = actionLabel(point)
            Color.clear
                .contentShape(Rectangle())
                .frame(width: area.width, height: area.height)
                .onTapGesture { tap(point) }
                .position(x: area.midX, y: area.midY)
                .accessibilityElement()
                .accessibilityLabel(action.map { "\(MorrisGeometry.name(of: point)), \($0)" } ?? "")
                .accessibilityAddTraits(action == nil ? [] : .isButton)
                .accessibilityHidden(action == nil)
        }
    }

    /// What a tap on a point would do, in words, if it would do anything.
    private func actionLabel(_ point: Int) -> String? {
        guard isLive else { return nil }
        let bit = NineMensMorris.bit(point)
        switch phase {
        case .removing:
            return takeable & bit != 0 ? "take this piece" : nil
        case .placing:
            return state.emptyPoints & bit != 0 ? "place a piece here" : nil
        case .sliding, .flying:
            if lifted == point { return "lifted, tap to put down" }
            if targets & bit != 0 { return "move here" }
            let own = state.pieces(of: state.toMove) & bit != 0
            return own && NineMensMorris.destinations(from: point, in: state) != 0 ? "lift this piece" : nil
        }
    }

    private func tap(_ point: Int) {
        guard isLive else { return }
        let bit = NineMensMorris.bit(point)
        switch phase {
        case .removing:
            if takeable & bit != 0 { context.play(.remove(point)) }
        case .placing:
            if state.emptyPoints & bit != 0 { context.play(.place(point)) }
        case .sliding, .flying:
            if state.pieces(of: state.toMove) & bit != 0 {
                // Lift a piece that can go somewhere, or put it down again.
                if lifted == point {
                    selected = nil
                } else if NineMensMorris.destinations(from: point, in: state) != 0 {
                    selected = point
                }
            } else if let lifted, targets & bit != 0 {
                selected = nil
                context.play(.move(from: lifted, to: point))
            } else {
                selected = nil
            }
        }
    }
}
