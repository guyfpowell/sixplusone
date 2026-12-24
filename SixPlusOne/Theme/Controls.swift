import SwiftUI

/// The main action on a screen: black lacquer in light mode, bone in dark.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.font(20, .semibold))
            .foregroundStyle(Theme.buttonText)
            // A long label wraps between words and the button grows; it is never cut short.
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Theme.buttonFill)
                    .overlay {
                        // The same light on the top edge as the pieces.
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(0.25), .clear],
                                                         startPoint: .top, endPoint: .center))
                    }
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 5)
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// A quiet word such as Done or Cancel. The whole 44 point square is the button, not only the letters.
struct QuietButtonStyle: ButtonStyle {
    var weight: Typeface.Weight = .regular
    var color = Theme.secondaryText
    var alignment = Alignment.leading

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.font(17, weight))
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(color)
            .frame(minWidth: 44, minHeight: 44, alignment: alignment)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// An underlined word, such as Undo or Menu. Its baseline is the word's.
struct LinkButtonStyle: ButtonStyle {
    var size: CGFloat = 16
    /// Gets slightly smaller where it shares a narrow line, instead of keeping its full width.
    var shrinks = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.font(size))
            .underline()
            // One line, whole: a link never breaks in the middle of its words.
            .lineLimit(1).minimumScaleFactor(shrinks ? 0.75 : 1)
            .fixedSize(horizontal: !shrinks, vertical: false)
            .foregroundStyle(Theme.text)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}
