import SixPlusOneEngine
import SwiftUI

/// No.2 Dots and Boxes, on paper.
struct DotsAndBoxesEdition: GameEdition {
    let info = EditionInfo.all()[1]
    let rules = DotsAndBoxes()

    func status(for side: Side, in state: DotsAndBoxes.State) -> String? {
        switch rules.outcome(of: state) {
        case .ongoing:
            guard rules.sideToMove(in: state) == side else { return nil }
            return state.isGoingAgain ? "Box. Go again." : "Your move."
        case .win(let winner): return winner == side ? "Most boxes." : nil
        case .draw: return nil
        }
    }

    func detail(for side: Side, in state: DotsAndBoxes.State) -> String? {
        let count = state.boxes(of: side)
        return count == 1 ? "1 box" : "\(count) boxes"
    }

    func board(_ context: BoardContext<DotsAndBoxes>) -> some View {
        DotsAndBoxesBoard(rules: rules, context: context)
    }
}

struct DotsAndBoxesBoard: View {
    let rules: DotsAndBoxes
    let context: BoardContext<DotsAndBoxes>

    var body: some View {
        GeometryReader { proxy in
            let geometry = DotsAndBoxesGeometry(fitting: proxy.size)
            let winner = winner
            ZStack(alignment: .topLeading) {
                BoardSurface(material: .paper, outline: RoundedRectangle(cornerRadius: 3))
                boxes(geometry, winner: winner)
                lines(geometry)
                dots(geometry)
                taps(geometry)
            }
            .frame(width: geometry.side, height: geometry.side, alignment: .topLeading)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }

    private var winner: Side? {
        if case .win(let side) = rules.outcome(of: context.state) { side } else { nil }
    }

    /// The boxes the last line completed.
    private var justClaimed: Set<Int> {
        guard let line = context.lastMove else { return [] }
        return Set(DotsAndBoxes.boxes(beside: line).filter { context.state.owner(of: $0) != nil })
    }

    // MARK: - Drawing

    private func boxes(_ geometry: DotsAndBoxesGeometry, winner: Side?) -> some View {
        let fresh = justClaimed
        return ForEach(0 ..< DotsAndBoxes.boxCount, id: \.self) { box in
            if let owner = context.state.owner(of: box) {
                let isFresh = fresh.contains(box)
                let frame = geometry.box(box)
                ZStack {
                    Rectangle().fill(Theme.ink.opacity(isFresh ? 0.16 : 0))
                    Text(context.initial(owner))
                        .font(Typeface.font(geometry.spacing * 0.5, isFresh ? .bold : .regular))
                        .foregroundStyle(Theme.ink)
                }
                .frame(width: frame.width, height: frame.height)
                .dimmedWhenWon(winner != nil && winner != owner)
                .position(x: frame.midX, y: frame.midY)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.25), value: isFresh)
                .accessibilityElement()
                .accessibilityLabel("Box \(box / DotsAndBoxes.size + 1), \(box % DotsAndBoxes.size + 1), \(context.initial(owner))")
            }
        }
    }

    private func lines(_ geometry: DotsAndBoxesGeometry) -> some View {
        ForEach(0 ..< DotsAndBoxes.lineCount, id: \.self) { line in
            if context.state.isDrawn(line) {
                DrawnLine(from: geometry.ends(of: line).from, to: geometry.ends(of: line).to,
                          width: line == context.lastMove ? geometry.lastLineWidth : geometry.lineWidth,
                          draws: line == context.lastMove)
            }
        }
    }

    private func dots(_ geometry: DotsAndBoxesGeometry) -> some View {
        let diameter = geometry.dotDiameter
        return ForEach(0 ..< DotsAndBoxes.dots * DotsAndBoxes.dots, id: \.self) { index in
            Circle()
                .fill(Theme.ink)
                .frame(width: diameter, height: diameter)
                .position(geometry.dot(row: index / DotsAndBoxes.dots, column: index % DotsAndBoxes.dots))
        }
    }

    /// A tap between two dots draws that line. Each line is also a button for VoiceOver.
    private func taps(_ geometry: DotsAndBoxesGeometry) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { point in
                    guard context.isInteractive, let line = geometry.line(at: point),
                          !context.state.isDrawn(line) else { return }
                    context.play(line)
                }
            ForEach(0 ..< DotsAndBoxes.lineCount, id: \.self) { line in
                if !context.state.isDrawn(line) && context.isInteractive {
                    let middle = geometry.midpoint(of: line)
                    let ends = DotsAndBoxes.ends(of: line)
                    Color.clear
                        .frame(width: geometry.spacing * 0.5, height: geometry.spacing * 0.5)
                        .allowsHitTesting(false)
                        .position(middle)
                        .accessibilityElement()
                        .accessibilityLabel("Line from row \(ends.from.row + 1), column \(ends.from.column + 1) to row \(ends.to.row + 1), column \(ends.to.column + 1)")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { context.play(line) }
                }
            }
        }
    }
}

/// A line in ink between two dots, drawn from the first as it appears if it is new.
private struct DrawnLine: View {
    let from: CGPoint
    let to: CGPoint
    let width: CGFloat
    let draws: Bool
    @State private var progress: CGFloat = 1
    @State private var hasStarted = false

    var body: some View {
        Path { path in
            path.move(to: from)
            path.addLine(to: to)
        }
        .trim(from: 0, to: progress)
        .stroke(Theme.ink, style: StrokeStyle(lineWidth: width, lineCap: .round))
        .animation(.easeOut(duration: 0.12), value: width)
        .onAppear {
            guard draws, !hasStarted else { return }
            hasStarted = true
            progress = 0
            withAnimation(.easeOut(duration: 0.18)) { progress = 1 }
        }
        .allowsHitTesting(false)
    }
}
