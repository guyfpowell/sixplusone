import SwiftUI

/// How a player's name shows whose turn it is.
struct TurnMark: Equatable {
    /// The brass counter, before the name of the player to move.
    let showsCounter: Bool
    /// Full ink at semibold, against regular at 35 per cent.
    let isEmphasised: Bool

    static let nameOpacity = 0.35
    /// Shrinking away and growing in.
    static let duration = 0.25

    /// `end` is how the game finished, if it has. Then nobody has a counter, and the name
    /// of the winner (or of both players, in a draw) stays in full ink.
    static func of(_ seat: Seat, toMove: Seat, end: GameEnd?) -> TurnMark {
        guard let end else { return TurnMark(showsCounter: seat == toMove, isEmphasised: seat == toMove) }
        return TurnMark(showsCounter: false, isEmphasised: end.winner == nil || end.winner == seat)
    }
}

/// A player's name, status and controls.
struct PlayerPanel: View {
    /// A move made in words, such as "Take this stone".
    struct Offer {
        let title: String
        let action: () -> Void
    }

    let name: String
    let detail: String?
    let status: String?
    let mark: TurnMark
    var offer: Offer?
    let undo: (() -> Void)?
    let menu: (() -> Void)?
    let layout: GameLayout
    /// Everything in one centred row, for the sides of the screen.
    var isInline = false
    var place = GameLayout.Place.bottom
    /// The safe area at the screen edge this panel is against.
    var edgeInset: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if isInline {
                HStack(alignment: .firstTextBaseline, spacing: 28) {
                    nameRow
                    if let detail { small(detail) }
                    if let status { small(status) }
                    controls
                }
            } else {
                lines
            }
        }
    }

    /// The two lines, each set by its baseline.
    private var lines: some View {
        let isTop = place == .top
        let edge = layout.edgeBaseline(place, inset: edgeInset)
        // Below the board the name is the inner line; above it, upright, the outer one.
        let nameOffset = isTop ? edge : edge + layout.lineGap
        let controlsOffset = isTop ? edge + layout.lineGap : edge

        return ZStack(alignment: isTop ? .top : .bottom) {
            Color.clear
            HStack(alignment: .firstTextBaseline) {
                nameRow
                Spacer(minLength: 12)
                if let status { small(status) }
            }
            .alignmentGuide(isTop ? .top : .bottom) {
                $0[.firstTextBaseline] + (isTop ? -nameOffset : nameOffset)
            }
            HStack(alignment: .firstTextBaseline, spacing: 24) {
                if let detail { small(detail) }
                Spacer(minLength: 0)
                controls
            }
            .alignmentGuide(isTop ? .top : .bottom) {
                $0[.firstTextBaseline] + (isTop ? -controlsOffset : controlsOffset)
            }
        }
        .frame(height: layout.panelHeight(place, inset: edgeInset))
    }

    /// The height of a capital letter in the name's own face.
    private var counterSize: CGFloat { Typeface.uiFont(layout.nameSize, .semibold).capHeight.rounded() }

    private var animation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: TurnMark.duration)
    }

    /// The counter's place is kept at both names, so that no name moves when the turn passes.
    private var nameRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: max(6, counterSize * 0.4)) {
            counter
            nameText
        }
    }

    private var counter: some View {
        Circle()
            .fill(Theme.brass)
            .overlay { Circle().strokeBorder(Theme.brassEdge, lineWidth: 0.75) }
            .frame(width: counterSize, height: counterSize)
            .scaleEffect(mark.showsCounter ? 1 : 0.001)
            .opacity(mark.showsCounter ? 1 : 0)
            .animation(animation, value: mark.showsCounter)
            // Sits on the name's baseline, so its middle is half a capital above it.
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
            .accessibilityHidden(true)
    }

    private var nameText: some View {
        Text(name)
            .font(Typeface.font(layout.nameSize, mark.isEmphasised ? .semibold : .regular))
            .foregroundStyle(Theme.text)
            .opacity(mark.isEmphasised ? 1 : TurnMark.nameOpacity)
            .animation(animation, value: mark.isEmphasised)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .layoutPriority(1)
            .accessibilityValue(mark.showsCounter ? "To move" : "")
    }

    private func small(_ string: String) -> some View {
        Text(string)
            .font(Typeface.font(layout.textSize))
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    @ViewBuilder private var controls: some View {
        if let offer {
            Button(offer.title, action: offer.action).buttonStyle(LinkButtonStyle(size: layout.linkSize))
        }
        if let undo {
            Button("Undo", action: undo).buttonStyle(LinkButtonStyle(size: layout.linkSize))
        }
        if let menu {
            Button("Menu", action: menu).buttonStyle(LinkButtonStyle(size: layout.linkSize))
        }
    }
}

/// Turns its content to face a seat, swapping width and height for a quarter turn.
struct Turned<Content: View>: View {
    let degrees: Double
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            let quarter = abs(degrees) == 90
            content
                .frame(width: quarter ? proxy.size.height : proxy.size.width,
                       height: quarter ? proxy.size.width : proxy.size.height)
                .rotationEffect(.degrees(degrees))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}
