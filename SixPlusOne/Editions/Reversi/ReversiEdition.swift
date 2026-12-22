import SixPlusOneEngine
import SwiftUI

/// No.4 Reversi, on baize.
struct ReversiEdition: GameEdition {
    let info = EditionInfo.all()[3]
    let rules = Reversi()

    var boardRatio: CGFloat { ReversiGeometry.ratio }

    func status(for side: Side, in state: Reversi.State) -> String? {
        status(for: side, in: state, opponent: "Your opponent")
    }

    func status(for side: Side, in state: Reversi.State, opponent: String) -> String? {
        switch rules.outcome(of: state) {
        case .ongoing:
            if rules.sideToMove(in: state) == side {
                // The other side was passed over, so it is still your turn.
                return state.note.passed == side.opponent ? "\(opponent) has no move. Yours again." : "Your move."
            }
            return state.note.passed == side ? "No move." : nil
        case .win(let winner):
            return winner == side ? "Most discs." : nil
        case .draw:
            return nil
        }
    }

    func detail(for side: Side, in state: Reversi.State) -> String? {
        let count = state.count(of: side)
        return count == 1 ? "1 disc" : "\(count) discs"
    }

    func drawReason(in state: Reversi.State) -> String? {
        "\(state.count(of: .black)) discs each."
    }

    func board(_ context: BoardContext<Reversi>) -> some View {
        ReversiBoard(rules: rules, context: context)
    }
}

struct ReversiBoard: View {
    let rules: Reversi
    let context: BoardContext<Reversi>

    private var winner: Side? {
        if case .win(let side) = rules.outcome(of: context.state) { side } else { nil }
    }

    var body: some View {
        GeometryReader { proxy in
            let geometry = ReversiGeometry(fitting: proxy.size)
            // Where you may play, while it is your turn to.
            let legal = context.isInteractive ? Reversi.moves(in: context.state) : 0

            ZStack(alignment: .topLeading) {
                BoardSurface(material: .baize,
                             outline: RoundedRectangle(cornerRadius: geometry.cornerRadius))
                lines(geometry)
                discs(geometry)
                dots(geometry, legal: legal)
                squares(geometry, legal: legal)
            }
            .frame(width: geometry.side, height: geometry.side, alignment: .topLeading)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            // Discs arrive and turn over rather than jump.
            .animation(.easeInOut(duration: 0.3), value: context.state)
        }
    }

    // MARK: - Drawing

    private func lines(_ geometry: ReversiGeometry) -> some View {
        Path { path in
            let grid = geometry.grid
            for index in 0 ... Reversi.size {
                let offset = CGFloat(index) * geometry.cell
                path.move(to: CGPoint(x: grid.minX + offset, y: grid.minY))
                path.addLine(to: CGPoint(x: grid.minX + offset, y: grid.maxY))
                path.move(to: CGPoint(x: grid.minX, y: grid.minY + offset))
                path.addLine(to: CGPoint(x: grid.maxX, y: grid.minY + offset))
            }
        }
        .stroke(Color.black.opacity(0.38), lineWidth: max(0.5, geometry.cell * 0.012))
    }

    private func discs(_ geometry: ReversiGeometry) -> some View {
        let state = context.state
        let size = geometry.cell * ReversiGeometry.discSize
        let winner = winner
        return ForEach(Reversi.squares(in: state.black | state.white), id: \.self) { square in
            if let side = state.disc(at: square) {
                PieceView(side: side)
                    .frame(width: size, height: size)
                    // Everything the loser holds fades, but the last move stays marked.
                    .dimmedWhenWon(winner != nil && winner != side)
                    .overlay { rings(square, in: geometry) }
                    .position(geometry.center(of: square))
                    .transition(.scale(scale: 0.5).combined(with: .opacity))
                    .accessibilityElement()
                    .accessibilityLabel("\(ReversiGeometry.name(of: square)), \(side == .black ? "black" : "white") disc")
            }
        }
    }

    /// The disc just placed is ringed, and the discs it turned are outlined.
    @ViewBuilder private func rings(_ square: Int, in geometry: ReversiGeometry) -> some View {
        let reach = -geometry.cell * 0.075
        if context.state.note.placed == square {
            Circle()
                .strokeBorder(Theme.bone, lineWidth: geometry.cell * 0.05)
                .padding(reach)
        } else if context.state.wasTurned(square) {
            Circle()
                .strokeBorder(Theme.bone.opacity(0.7), lineWidth: geometry.cell * 0.026)
                .padding(reach)
        }
    }

    private func dots(_ geometry: ReversiGeometry, legal: UInt64) -> some View {
        let size = geometry.cell * ReversiGeometry.dotSize
        return ForEach(Reversi.squares(in: legal), id: \.self) { square in
            Circle()
                .fill(Theme.bone.opacity(0.5))
                .frame(width: size, height: size)
                .position(geometry.center(of: square))
                .allowsHitTesting(false)
        }
    }

    /// A tap on any legal square plays it. The rest do nothing.
    private func squares(_ geometry: ReversiGeometry, legal: UInt64) -> some View {
        ForEach(0 ..< Reversi.squareCount, id: \.self) { square in
            let isLegal = legal & Reversi.bit(square) != 0
            let rect = geometry.rect(of: square)
            Color.clear
                .contentShape(Rectangle())
                .frame(width: rect.width, height: rect.height)
                .onTapGesture { if isLegal { context.play(square) } }
                .position(x: rect.midX, y: rect.midY)
                .accessibilityElement()
                .accessibilityLabel(isLegal ? "\(ReversiGeometry.name(of: square)), you can play here" : "")
                .accessibilityAddTraits(isLegal ? .isButton : [])
                .accessibilityHidden(!isLegal)
        }
    }
}
