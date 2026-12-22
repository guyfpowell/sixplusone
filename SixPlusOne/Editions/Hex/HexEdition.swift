import SixPlusOneEngine
import SwiftUI

/// No.7 Hex, on basalt.
struct HexEdition: GameEdition {
    let info = EditionInfo.all()[6]
    let rules = Hex()

    var boardRatio: CGFloat { HexGeometry.ratio }

    func status(for side: Side, in state: Hex.State) -> String? {
        status(for: side, in: state, opponent: "Your opponent")
    }

    func status(for side: Side, in state: Hex.State, opponent: String) -> String? {
        switch rules.outcome(of: state) {
        case .win(let winner):
            guard winner == side else { return nil }
            return Self.direction(of: side) + "."
        case .draw:
            return nil
        case .ongoing:
            guard rules.sideToMove(in: state) == side else { return nil }
            // Black's first stone has been taken, and is white now.
            return Hex.wasSwapped(state) ? "\(opponent) took your stone. Your move." : "Your move."
        }
    }

    /// Which way each side joins its edges, until the game is won.
    func detail(for side: Side, in state: Hex.State) -> String? {
        rules.outcome(of: state) == .ongoing ? Self.direction(of: side) : nil
    }

    /// Hex cannot be drawn.
    func drawReason(in state: Hex.State) -> String? { nil }

    func offer(for side: Side, in state: Hex.State) -> BoardOffer<Hex.Move>? {
        side == .white && Hex.offersSwap(in: state) ? BoardOffer(title: "Take this stone", move: .swap) : nil
    }

    static func direction(of side: Side) -> String {
        side == .black ? "Top to bottom" : "Left to right"
    }

    func board(_ context: BoardContext<Hex>) -> some View {
        HexBoard(rules: rules, context: context)
    }
}

struct HexBoard: View {
    let rules: Hex
    let context: BoardContext<Hex>

    private struct Stone: Identifiable {
        let cell: Int
        let side: Side
        /// A cell that changes colour is a different stone.
        var id: Int { cell * 2 + (side == .white ? 1 : 0) }
    }

    private var state: Hex.State { context.state }

    /// Whether a tap can play: it is a person's turn and the game is on.
    private var isLive: Bool { context.isInteractive && state.winner == nil }

    var body: some View {
        GeometryReader { proxy in
            let geometry = HexGeometry(fitting: proxy.size, isVertical: context.isVertical)
            let chain = Set(Hex.winningChain(in: state))
            let stones = (state.black.cells.map { Stone(cell: $0, side: .black) }
                + state.white.cells.map { Stone(cell: $0, side: .white) }).sorted { $0.cell < $1.cell }

            ZStack(alignment: .topLeading) {
                BoardSurface(material: .basalt,
                             outline: HexOutline(isVertical: geometry.isVertical))
                edges(geometry)
                cells(geometry)
                ForEach(stones) { stone in
                    stoneView(stone, chain: chain, geometry)
                }
                taps(geometry)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            // Stones arrive, and a taken stone is replaced, rather than jump.
            .animation(.easeInOut(duration: 0.3), value: state)
        }
    }

    // MARK: - Drawing

    /// White's edges are bars of bone, black's are dark bars outlined in bone.
    private func edges(_ geometry: HexGeometry) -> some View {
        ZStack {
            ForEach([false, true], id: \.self) { far in
                bar(geometry.edge(of: .black, far: far), side: .black, geometry)
                bar(geometry.edge(of: .white, far: far), side: .white, geometry)
            }
        }
        .allowsHitTesting(false)
    }

    private func bar(_ edge: (from: CGPoint, to: CGPoint), side: Side, _ geometry: HexGeometry) -> some View {
        let path = Path { path in
            path.move(to: edge.from)
            path.addLine(to: edge.to)
        }
        let width = geometry.radius * (side == .white ? 0.26 : 0.16)
        return ZStack {
            if side == .black {
                path.stroke(Theme.bone.opacity(0.8), style: StrokeStyle(lineWidth: width + geometry.radius * 0.07, lineCap: .round))
            }
            path.stroke(side == .white ? Theme.bone : Theme.ink,
                        style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }

    /// The cells are grey stone, lighter than the dark board around them.
    private func cells(_ geometry: HexGeometry) -> some View {
        Texture(name: "basalt")
            .overlay { Color(white: 0.3).blendMode(.plusLighter) }
            .compositingGroup()
            .frame(width: geometry.size.width, height: geometry.size.height)
            .mask { geometry.hexagons(inset: geometry.radius * 0.02) }
            .overlay {
                geometry.hexagons()
                    .stroke(Color.black.opacity(0.5), lineWidth: max(0.5, geometry.radius * 0.035))
            }
            .allowsHitTesting(false)
    }

    private func stoneView(_ stone: Stone, chain: Set<Int>, _ geometry: HexGeometry) -> some View {
        let size = geometry.flats * HexGeometry.stoneSize
        let isWon = state.winner != nil
        let inChain = chain.contains(stone.cell)
        return PieceView(side: stone.side)
            .frame(width: size, height: size)
            // Everything outside the winning chain fades.
            .dimmedWhenWon(isWon && !inChain)
            .overlay {
                // The winning chain is ringed; before that, the stone just placed.
                if inChain {
                    Circle().strokeBorder(Theme.bone, lineWidth: geometry.flats * 0.06)
                        .padding(-geometry.flats * 0.07)
                } else if !isWon && state.last == stone.cell {
                    Circle().strokeBorder(Theme.bone.opacity(0.9), lineWidth: geometry.flats * 0.05)
                        .padding(-geometry.flats * 0.07)
                }
            }
            .position(geometry.center(of: stone.cell))
            .transition(.scale(scale: 0.5).combined(with: .opacity))
            .accessibilityElement()
            .accessibilityLabel("\(HexGeometry.name(of: stone.cell)), \(stone.side == .black ? "black" : "white") stone")
    }

    // MARK: - Taps

    /// A tap on any empty cell plays it while it is a person's turn.
    private func taps(_ geometry: HexGeometry) -> some View {
        let frame = geometry.isVertical
            ? CGSize(width: geometry.radius * 2, height: geometry.flats)
            : CGSize(width: geometry.flats, height: geometry.radius * 2)
        return ForEach(0 ..< Hex.cellCount, id: \.self) { cell in
            let isPlayable = isLive && state.isEmpty(cell)
            Color.clear
                .frame(width: frame.width, height: frame.height)
                .contentShape(HexagonShape(isVertical: geometry.isVertical))
                .onTapGesture { if isPlayable { context.play(.place(cell)) } }
                .position(geometry.center(of: cell))
                .accessibilityElement()
                .accessibilityLabel(isPlayable ? "\(HexGeometry.name(of: cell)), you can play here" : "")
                .accessibilityAddTraits(isPlayable ? .isButton : [])
                .accessibilityHidden(!isPlayable)
        }
    }
}
