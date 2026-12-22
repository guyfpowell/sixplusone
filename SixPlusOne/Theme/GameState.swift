import SixPlusOneEngine
import SwiftUI

// The shared language for what is happening on a board.

/// A black or white piece, lacquer or bone.
struct PieceView: View {
    let side: Side

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            Circle()
                .fill(side == .black ? Theme.ink : Theme.bone)
                .overlay {
                    // Light catches the top edge; the bottom edge falls into shadow.
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(side == .black ? 0.22 : 0.9), .clear,
                                         .black.opacity(side == .black ? 0.5 : 0.22)],
                                startPoint: .top, endPoint: .bottom),
                            lineWidth: max(1, size * 0.06))
                }
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.35), radius: size * 0.05, y: size * 0.04)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}

/// Where the selected piece can go.
struct TargetDot: View {
    var color: Color = Theme.bone

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height) * 0.34
            Circle().fill(color.opacity(0.7))
                .frame(width: size, height: size)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}

/// A hollow ring: somewhere a piece can go.
struct TargetRing: View {
    var color: Color = Theme.bone

    var body: some View {
        Circle().strokeBorder(color.opacity(0.6), lineWidth: 2.5)
    }
}

extension View {
    /// The selected piece rises off the board.
    func liftedPiece(_ isLifted: Bool) -> some View {
        scaleEffect(isLifted ? 1.07 : 1)
            .offset(y: isLifted ? -6 : 0)
            .shadow(color: .black.opacity(isLifted ? 0.4 : 0), radius: 8, y: 10)
            .animation(.spring(duration: 0.2), value: isLifted)
    }

    /// The move just made, a mill, or a winning line.
    func boneRing(_ isShown: Bool) -> some View {
        overlay {
            if isShown { Circle().strokeBorder(Theme.bone, lineWidth: 3).padding(-3) }
        }
    }

    /// A piece about to be taken.
    func threatRing(_ isShown: Bool) -> some View {
        overlay {
            // The light-mode red in both modes, as it sits on the board and not the screen.
            if isShown { Circle().strokeBorder(Color(uiColor: UIColor(hex: 0xA42818)), lineWidth: 3) }
        }
    }

    /// Everything outside the winning line fades when a game is won.
    func dimmedWhenWon(_ isDimmed: Bool) -> some View {
        opacity(isDimmed ? 0.4 : 1).animation(.easeInOut(duration: 0.3), value: isDimmed)
    }
}
