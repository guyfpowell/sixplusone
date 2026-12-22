import SwiftUI

/// The main action on a screen: black lacquer in light mode, bone in dark.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.font(20, .semibold))
            .foregroundStyle(Theme.buttonText)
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

/// An underlined word, such as Undo or Menu. Its baseline is the word's.
struct LinkButtonStyle: ButtonStyle {
    var size: CGFloat = 16

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.font(size))
            .underline()
            .foregroundStyle(Theme.text)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}
