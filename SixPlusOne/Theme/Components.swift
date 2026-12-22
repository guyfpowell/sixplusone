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

/// The top of a full page: Done at the leading edge and a title in the middle.
struct PageHeader: View {
    let title: String?
    var leading = "Done"
    let done: () -> Void
    var trailing: (title: String, action: () -> Void)?

    var body: some View {
        ZStack {
            if let title {
                Text(title).typeface(24, .semibold).foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack {
                Button(leading, action: done)
                    .font(Typeface.font(17))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                Spacer()
                if let trailing {
                    Button(trailing.title, action: trailing.action)
                        .font(Typeface.font(17, .semibold))
                        .foregroundStyle(Theme.text)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
            }
        }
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

/// Two or three choices side by side, the chosen one filled in the lacquer.
struct Segmented<Value: Hashable>: View {
    let options: [(title: String, value: Value)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let chosen = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title)
                        .typeface(17)
                        .foregroundStyle(chosen ? Theme.buttonText : Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(chosen ? Theme.buttonFill : .clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.text.opacity(0.8), lineWidth: 1) }
        .frame(minHeight: 40)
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

/// A rounded alert in the screens' style, over a dimmed ground: Delete Ben?
struct ConfirmDialog: View {
    let title: String
    let message: String
    let cancel: () -> Void
    let confirmTitle: String
    let confirm: () -> Void

    var body: some View {
        ZStack {
            Theme.dimming.ignoresSafeArea().onTapGesture(perform: cancel)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).typeface(20, .semibold)
                Text(message)
                    .typeface(16)
                    .padding(.top, 14).padding(.bottom, 20)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 0) {
                    dialogButton("Cancel", color: Theme.text, weight: .regular, action: cancel)
                    Theme.lines.frame(width: 1)
                    dialogButton(confirmTitle, color: Theme.alert, weight: .semibold, action: confirm)
                }
                .frame(height: 48)
                .overlay(alignment: .top) { Hairline() }
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 20).padding(.top, 23).padding(.bottom, 8)
            .frame(maxWidth: 302)
            .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 14))
            .padding(24)
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }

    private func dialogButton(_ title: String, color: Color, weight: Typeface.Weight,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).typeface(17, weight).foregroundStyle(color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
