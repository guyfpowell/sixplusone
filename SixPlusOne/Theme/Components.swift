import SwiftUI

extension BoardMaterial {
    /// The ink for words laid on this material: bone on the dark ones.
    var labelColor: Color {
        switch self {
        case .paper: Color(uiColor: UIColor(hex: 0x3A332B))
        case .brass: Color(uiColor: UIColor(hex: 0x4A3A22))
        default: Theme.bone
        }
    }
}

/// A small tracked heading in capitals, such as RIVALRIES.
struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .typeface(13)
            .tracking(2.2)
            .foregroundStyle(Theme.secondaryText)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A hairline between rows.
struct Hairline: View {
    var body: some View {
        Theme.lines.frame(height: 1)
    }
}

/// A switch in the pieces' materials: lacquer with a bone knob, bone with a dark one in dark mode.
struct LacquerToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            Button {
                configuration.isOn.toggle()
            } label: {
                Capsule()
                    .fill(configuration.isOn ? Theme.buttonFill : Theme.lines)
                    .frame(width: 51, height: 31)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(configuration.isOn ? Theme.buttonText : Theme.sheet)
                            .padding(2)
                            .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
                    }
                    .animation(.easeOut(duration: 0.15), value: configuration.isOn)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(configuration.isOn ? "On" : "Off")
        }
    }
}

/// Plain text with an underline, for the small actions in the sheets.
struct UnderlinedButton: View {
    let title: String
    var size: CGFloat = 17
    var color = Theme.text
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(LinkButtonStyle(size: size))
    }
}
