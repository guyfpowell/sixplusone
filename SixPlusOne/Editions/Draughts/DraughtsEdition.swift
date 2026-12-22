import SixPlusOneEngine
import SwiftUI

/// No.6 Draughts (Checkers in the US), on walnut.
struct DraughtsEdition: GameEdition {
    let info = EditionInfo.all()[5]
    let rules = Draughts()

    var boardRatio: CGFloat { DraughtsGeometry.ratio }

    func status(for side: Side, in state: Draughts.State) -> String? {
        status(for: side, in: state, opponent: "Your opponent")
    }

    func status(for side: Side, in state: Draughts.State, opponent: String) -> String? {
        switch rules.outcome(of: state) {
        case .win(let winner):
            guard winner == side else { return nil }
            return state.count(of: side.opponent) == 0 ? "\(opponent) has no pieces left." : "\(opponent) has no move."
        case .draw:
            return nil
        case .ongoing:
            if rules.sideToMove(in: state) == side {
                if state.jumper != nil { return "Keep jumping." }
                return Draughts.mustJump(in: state) ? "Your move. A capture is on." : "Your move."
            }
            // The side that has just crowned a piece is told so while the other replies.
            return state.note.crowned ? "Crowned." : nil
        }
    }

    /// How many of the opponent's pieces each side has taken.
    func detail(for side: Side, in state: Draughts.State) -> String? {
        let taken = Draughts.piecesEach - state.count(of: side.opponent)
        return taken > 0 ? "\(taken) taken" : nil
    }

    func drawReason(in state: Draughts.State) -> String? {
        "Forty moves each without a capture or a crowning."
    }

    func board(_ context: BoardContext<Draughts>) -> some View {
        DraughtsBoard(rules: rules, context: context)
    }
}

/// Keeps track of which piece is which as the game goes on, so that a piece that moves
/// slides across the board and does not fade out in one place and in at another.
final class DraughtsTracker {
    private var last: Draughts.State
    private var ids: [Int: Int] = [:]
    private var next = 0

    init(_ state: Draughts.State) {
        last = state
        for square in Draughts.squares(in: state.black | state.white) {
            ids[square] = next
            next += 1
        }
    }

    /// The identity of the piece on each occupied square.
    func ids(for state: Draughts.State) -> [Int: Int] {
        if state == last && state.note == last.note { return ids }
        var fresh: [Int: Int] = [:]
        let note = state.note
        for square in Draughts.squares(in: state.black | state.white) {
            if let old = ids[square], last.piece(at: square) == state.piece(at: square) {
                fresh[square] = old
            } else if square == note.to, let from = note.from, let old = ids[from],
                      last.piece(at: from) == state.piece(at: square) {
                // The piece that has just moved here.
                fresh[square] = old
            } else {
                fresh[square] = next
                next += 1
            }
        }
        ids = fresh
        last = state
        return fresh
    }
}

struct DraughtsBoard: View {
    let rules: Draughts
    let context: BoardContext<Draughts>

    /// The piece lifted, to be moved.
    @State private var selected: Int?
    @State private var tracker: DraughtsTracker

    init(rules: Draughts, context: BoardContext<Draughts>) {
        self.rules = rules
        self.context = context
        _tracker = State(initialValue: DraughtsTracker(context.state))
    }

    private static let red = Color(uiColor: UIColor(hex: 0xA42818))
    /// The mark for a capture that must be made.
    private static let gold = Color(uiColor: UIColor(hex: 0xD2A24C))

    private struct Piece: Identifiable {
        let id: Int
        let square: Int
        let side: Side
        let isKing: Bool
        let isTaken: Bool
    }

    private var state: Draughts.State { context.state }

    private var winner: Side? {
        if case .win(let side) = rules.outcome(of: state) { side } else { nil }
    }

    /// Whether a tap can do anything: it is a person's turn and the game is on.
    private var isLive: Bool { context.isInteractive && rules.outcome(of: state) == .ongoing }

    /// The lifted piece: the one in the middle of a run of jumps, or the one tapped.
    private var lifted: Int? {
        guard isLive else { return nil }
        if let jumper = state.jumper { return jumper }
        guard let selected, Draughts.destinations(from: selected, in: state) != 0 else { return nil }
        return selected
    }

    /// Where the lifted piece may go.
    private var targets: UInt64 {
        lifted.map { Draughts.destinations(from: $0, in: state) } ?? 0
    }

    /// Where a capture that must be made would land, while nothing is lifted.
    private var captureHints: UInt64 {
        guard isLive, lifted == nil, Draughts.mustJump(in: state) else { return 0 }
        return Draughts.squares(in: state.pieces(of: state.toMove)).reduce(0) {
            $0 | Draughts.destinations(from: $1, in: state)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let geometry = DraughtsGeometry(fitting: proxy.size, isTurned: context.blackSeat == .far)
            let ids = tracker.ids(for: state)
            let pieces = ids.compactMap { square, id in
                state.piece(at: square).map {
                    Piece(id: id, square: square, side: $0, isKing: state.isKing(at: square),
                          isTaken: state.isTaken(square))
                }
            }.sorted { $0.id < $1.id }

            ZStack(alignment: .topLeading) {
                BoardSurface(material: .walnut,
                             outline: RoundedRectangle(cornerRadius: geometry.cornerRadius))
                lightSquares(geometry)
                trail(geometry)
                dots(captureHints, color: Self.gold, geometry)
                dots(targets, color: Theme.bone, geometry)
                ForEach(pieces) { piece in
                    pieceView(piece, geometry)
                }
                taps(geometry)
            }
            .frame(width: geometry.side, height: geometry.side, alignment: .topLeading)
            .overlay {
                // A thin brass edge, as on the screens, in light and dark.
                RoundedRectangle(cornerRadius: geometry.cornerRadius)
                    .strokeBorder(ImagePaint(image: Image("brass")), lineWidth: max(1.5, geometry.cell * 0.035))
                    .allowsHitTesting(false)
            }
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            // Pieces slide, arrive and leave rather than jump.
            .animation(.easeInOut(duration: 0.3), value: state)
        }
        .onChange(of: state) { selected = nil }
        .onChange(of: context.isInteractive) { selected = nil }
    }

    // MARK: - Drawing

    /// The light squares are veneer laid over the walnut, which shows through on the dark ones.
    private func lightSquares(_ geometry: DraughtsGeometry) -> some View {
        Texture(name: "veneer")
            .frame(width: geometry.side, height: geometry.side)
            .mask {
                Path { path in
                    for square in 0 ..< Draughts.squareCount where !Draughts.isPlayable(square) {
                        path.addRect(geometry.rect(of: square))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: geometry.cornerRadius))
            .allowsHitTesting(false)
    }

    /// Where the last piece came from, and where pieces were taken.
    @ViewBuilder private func trail(_ geometry: DraughtsGeometry) -> some View {
        let note = state.note
        let width = geometry.cell * 0.03
        if let from = note.from, state.piece(at: from) == nil {
            Circle()
                .strokeBorder(Theme.bone.opacity(0.85), lineWidth: width)
                .frame(width: geometry.cell * 0.5, height: geometry.cell * 0.5)
                .position(geometry.center(of: from))
                .allowsHitTesting(false)
        }
        ForEach(Draughts.squares(in: note.captured), id: \.self) { square in
            if state.piece(at: square) == nil {
                Circle()
                    .strokeBorder(Self.red.opacity(0.75), lineWidth: width * 1.4)
                    .frame(width: geometry.cell * 0.5, height: geometry.cell * 0.5)
                    .position(geometry.center(of: square))
                    .allowsHitTesting(false)
            }
        }
    }

    private func dots(_ board: UInt64, color: Color, _ geometry: DraughtsGeometry) -> some View {
        ForEach(Draughts.squares(in: board), id: \.self) { square in
            TargetDot(color: color)
                .frame(width: geometry.cell, height: geometry.cell)
                .position(geometry.center(of: square))
                .transition(.opacity)
                .allowsHitTesting(false)
        }
    }

    private func pieceView(_ piece: Piece, _ geometry: DraughtsGeometry) -> some View {
        let size = geometry.cell * DraughtsGeometry.pieceSize
        let step = geometry.cell * DraughtsGeometry.kingStep
        return ZStack {
            // A king stands on a second piece.
            if piece.isKing {
                PieceView(side: piece.side).offset(y: step / 2)
            }
            PieceView(side: piece.side).offset(y: piece.isKing ? -step / 2 : 0)
        }
        .frame(width: size, height: size)
        // A piece that has been jumped stays, faint and ringed in red, until the turn ends.
        .opacity(piece.isTaken ? 0.5 : 1)
        .overlay {
            if piece.isTaken {
                Circle().strokeBorder(Self.red, lineWidth: geometry.cell * 0.05).padding(-geometry.cell * 0.03)
            }
        }
        // Everything the loser holds fades, but the winning move stays marked.
        .dimmedWhenWon(winner != nil && winner != piece.side)
        .overlay {
            if winner != nil && state.note.to == piece.square {
                Circle().strokeBorder(Theme.bone, lineWidth: geometry.cell * 0.05).padding(-geometry.cell * 0.06)
            }
        }
        .liftedPiece(lifted == piece.square)
        .position(geometry.center(of: piece.square))
        .transition(.scale(scale: 0.5).combined(with: .opacity))
        .accessibilityElement()
        .accessibilityLabel("\(DraughtsGeometry.name(of: piece.square)), \(piece.side == .black ? "black" : "white") \(piece.isKing ? "king" : "piece")")
    }

    // MARK: - Taps

    private func taps(_ geometry: DraughtsGeometry) -> some View {
        ForEach(0 ..< Draughts.squareCount, id: \.self) { square in
            if Draughts.isPlayable(square) {
                let rect = geometry.rect(of: square)
                let action = actionLabel(square)
                Color.clear
                    .contentShape(Rectangle())
                    .frame(width: rect.width, height: rect.height)
                    .onTapGesture { tap(square) }
                    .position(x: rect.midX, y: rect.midY)
                    .accessibilityElement()
                    .accessibilityLabel(action.map { "\(DraughtsGeometry.name(of: square)), \($0)" } ?? "")
                    .accessibilityAddTraits(action == nil ? [] : .isButton)
                    .accessibilityHidden(action == nil)
            }
        }
    }

    /// What a tap on a square would do, in words, if it would do anything.
    private func actionLabel(_ square: Int) -> String? {
        guard isLive else { return nil }
        let bit = Draughts.bit(square)
        if lifted == square { return state.jumper == nil ? "lifted, tap to put down" : "keep jumping from here" }
        if targets & bit != 0 { return "move here" }
        let own = state.pieces(of: state.toMove) & bit != 0
        return own && state.jumper == nil && Draughts.destinations(from: square, in: state) != 0 ? "lift this piece" : nil
    }

    private func tap(_ square: Int) {
        guard isLive else { return }
        let bit = Draughts.bit(square)
        if state.pieces(of: state.toMove) & bit != 0 {
            // Mid-run, only the piece that is jumping may go on.
            guard state.jumper == nil else { return }
            if lifted == square {
                selected = nil
            } else if Draughts.destinations(from: square, in: state) != 0 {
                selected = square
            } else {
                selected = nil
            }
        } else if let lifted, targets & bit != 0 {
            selected = nil
            context.play(Draughts.Move(from: lifted, to: square))
        } else if state.jumper == nil {
            selected = nil
        }
    }
}
