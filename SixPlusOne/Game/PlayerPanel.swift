import SwiftUI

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
    let isDimmed: Bool
    var offer: Offer?
    let undo: (() -> Void)?
    let menu: (() -> Void)?
    let layout: GameLayout
    /// Everything in one centred row, for the sides of the screen.
    var isInline = false
    var place = GameLayout.Place.bottom
    /// The safe area at the screen edge this panel is against.
    var edgeInset: CGFloat = 0

    var body: some View {
        Group {
            if isInline {
                HStack(alignment: .firstTextBaseline, spacing: 28) {
                    nameText
                    if let detail { small(detail) }
                    if let status { small(status) }
                    controls
                }
            } else {
                lines
            }
        }
        .opacity(isDimmed ? 0.6 : 1)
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
                nameText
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

    private var nameText: some View {
        Text(name)
            .font(Typeface.font(layout.nameSize, .semibold))
            .foregroundStyle(Theme.text)
            .lineLimit(1)
    }

    private func small(_ string: String) -> some View {
        Text(string)
            .font(Typeface.font(layout.textSize))
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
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
