import SixPlusOneEngine
import SwiftUI

/// No.1 Four in a Row, in enamel.
struct FourInARowEdition: GameEdition {
    let info = EditionInfo.all()[0]
    let rules = FourInARow()

    var boardRatio: CGFloat { FourInARowGeometry.ratio }

    func status(for side: Side, in state: FourInARow.State) -> String? {
        switch rules.outcome(of: state) {
        case .ongoing: rules.sideToMove(in: state) == side ? "Your move." : nil
        case .win(let winner): winner == side ? "Four in a row." : nil
        case .draw: nil
        }
    }

    func drawReason(in state: FourInARow.State) -> String? { "The board is full." }

    func board(_ context: BoardContext<FourInARow>) -> some View {
        FourInARowBoard(rules: rules, context: context)
    }
}

struct FourInARowBoard: View {
    let rules: FourInARow
    let context: BoardContext<FourInARow>

    var body: some View {
        GeometryReader { proxy in
            let geometry = FourInARowGeometry(fitting: proxy.size, isVertical: context.isVertical)
            let cell = geometry.cell
            let lit = Set(rules.winningCells(in: context.state))
            let isWon = !lit.isEmpty
            let newest = newestPiece

            ZStack(alignment: .topLeading) {
                face(geometry)
                holes(geometry)
                pieces(geometry, lit: lit, isWon: isWon, newest: newest)
                strip(geometry)
                columns(geometry)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            .animation(.easeInOut(duration: 0.3), value: isWon)
            .environment(\.cellSize, cell)
        }
    }

    /// Where the piece dropped last has come to rest.
    private var newestPiece: FourInARow.Cell? {
        guard let column = context.lastMove else { return nil }
        let height = context.state.height(of: column)
        return height > 0 ? FourInARow.Cell(column: column, row: height - 1) : nil
    }

    // MARK: - Drawing

    private func face(_ geometry: FourInARowGeometry) -> some View {
        BoardSurface(material: .enamel,
                     outline: RoundedRectangle(cornerRadius: geometry.cell * 0.07))
            .frame(width: geometry.face.width, height: geometry.face.height)
            .offset(x: geometry.face.minX, y: geometry.face.minY)
    }

    private func strip(_ geometry: FourInARowGeometry) -> some View {
        let shape = RoundedRectangle(cornerRadius: geometry.cell * 0.05)
        return Texture(name: BoardMaterial.enamel.textureName())
            .overlay(Color.black.opacity(0.32))
            .clipShape(shape)
            .shadow(color: .black.opacity(0.35), radius: geometry.cell * 0.12, x: 0, y: geometry.cell * 0.05)
            .frame(width: geometry.strip.width, height: geometry.strip.height)
            .offset(x: geometry.strip.minX, y: geometry.strip.minY)
    }

    private func holes(_ geometry: FourInARowGeometry) -> some View {
        let size = geometry.cell * FourInARowGeometry.pieceSize
        return ForEach(0 ..< FourInARow.columns, id: \.self) { column in
            ForEach(0 ..< FourInARow.rows, id: \.self) { row in
                Hole(isEntry: row == FourInARow.rows - 1)
                    .frame(width: size, height: size)
                    .position(geometry.center(column: column, row: row))
            }
        }
    }

    private func pieces(
        _ geometry: FourInARowGeometry, lit: Set<FourInARow.Cell>, isWon: Bool, newest: FourInARow.Cell?
    ) -> some View {
        let size = geometry.cell * FourInARowGeometry.pieceSize
        return ForEach(0 ..< FourInARow.columns, id: \.self) { column in
            ForEach(0 ..< context.state.height(of: column), id: \.self) { row in
                let place = FourInARow.Cell(column: column, row: row)
                if let side = context.state.piece(at: place) {
                    let isNewest = place == newest
                    let isLit = lit.contains(place)
                    FallingPiece(side: side, drop: isNewest ? geometry.dropOffset(row: row) : nil)
                        .frame(width: size, height: size)
                        .overlay {
                            // The win, or else the move just made.
                            if isLit || (isNewest && !isWon) {
                                Circle()
                                    .strokeBorder(Theme.bone, lineWidth: geometry.cell * 0.045)
                                    .padding(-geometry.cell * 0.065)
                            }
                        }
                        .dimmedWhenWon(isWon && !isLit)
                        .position(geometry.center(column: column, row: row))
                }
            }
        }
    }

    /// A tap anywhere along a column drops a piece into it.
    private func columns(_ geometry: FourInARowGeometry) -> some View {
        ForEach(0 ..< FourInARow.columns, id: \.self) { column in
            let area = geometry.tapArea(column: column)
            let isOpen = context.isInteractive && rules.landing(in: column, of: context.state) != nil
            Color.clear
                .contentShape(Rectangle())
                .frame(width: area.width, height: area.height)
                .onTapGesture { if isOpen { context.play(column) } }
                .offset(x: area.minX, y: area.minY)
                .accessibilityElement()
                .accessibilityLabel("Column \(column + 1)")
                .accessibilityAddTraits(.isButton)
        }
    }
}

// MARK: - Parts

private struct CellSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat = 40
}

extension EnvironmentValues {
    fileprivate var cellSize: CGFloat {
        get { self[CellSizeKey.self] }
        set { self[CellSizeKey.self] = newValue }
    }
}

/// A hole in the enamel. The ones where pieces go in are faintly ringed.
private struct Hole: View {
    let isEntry: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            Circle()
                .fill(Color.black.opacity(0.45))
                .overlay {
                    // The far edge is in shadow and the near edge catches the light.
                    Circle().strokeBorder(
                        LinearGradient(colors: [.black.opacity(0.4), .clear, .white.opacity(0.14)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: max(1, size * 0.06))
                }
                .overlay {
                    if isEntry {
                        Circle().strokeBorder(Theme.bone.opacity(0.4), lineWidth: max(1, size * 0.025))
                    }
                }
        }
    }
}

/// A piece that falls into place the first time it is shown, if it has a drop.
private struct FallingPiece: View {
    let side: Side
    let drop: CGSize?
    @Environment(\.cellSize) private var cell
    @State private var hasLanded = false

    var body: some View {
        PieceView(side: side)
            .offset(hasLanded || drop == nil ? .zero : drop!)
            .onAppear {
                guard let drop else { return }
                let cells = max(abs(drop.width), abs(drop.height)) / max(cell, 1)
                withAnimation(.easeIn(duration: 0.14 + 0.05 * Double(cells))) { hasLanded = true }
            }
    }
}
