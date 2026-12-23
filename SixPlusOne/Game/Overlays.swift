import SwiftUI

/// What is laid over the board.
enum Overlay: Equatable {
    case menu, rules, resign, result
}

extension EnvironmentValues {
    /// The safe area at whichever screen edge a sheet is rising from.
    @Entry var sheetEdgeInset: CGFloat = 0
}

/// A sheet rising from the bottom edge of whoever it faces: the handle, then its content one item under
/// another, as tall as the content.
struct BottomSheet<Content: View>: View {
    @Environment(\.sheetEdgeInset) private var edgeInset
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 0) {
                Capsule().fill(Theme.lines)
                    .frame(width: 36, height: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                content
            }
            .padding(.horizontal, 24)
            .padding(.bottom, edgeInset + 16)
            .frame(maxWidth: 480)
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20)
                    .fill(Theme.sheet)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct MenuSheet: View {
    let title: String
    let resume: () -> Void
    let rules: () -> Void
    let save: () -> Void
    let resign: () -> Void
    /// A free game is never saved, so leaving it is just leaving.
    var savesGame = true

    var body: some View {
        BottomSheet {
            Text(title)
                .typeface(15)
                .foregroundStyle(Theme.secondaryText)
                .padding(.top, 8)
                .padding(.bottom, 20)
            row("Resume", action: resume)
            row("Rules", action: rules)
            row(savesGame ? "Save and leave" : "Leave", action: save)
            row("Resign", color: Theme.alert, action: resign)
        }
    }

    private func row(_ title: String, color: Color = Theme.text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .typeface(19)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(Rectangle())
                .overlay(alignment: .top) { Theme.lines.frame(height: 1) }
        }
        .buttonStyle(.plain)
    }
}

/// The rules, over the game.
struct RulesSheet: View {
    let edition: EditionInfo
    let done: () -> Void

    var body: some View {
        // The rules scroll; Done stays in view below them.
        BottomSheet {
            ScrollView {
                RulesBody(edition: edition, titleSize: 28).padding(.top, 8)
            }
            .frame(maxHeight: 470)
            Button("Done", action: done)
                .buttonStyle(LinkButtonStyle())
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
        }
    }
}

struct ResignDialog: View {
    let winner: String
    let cancel: () -> Void
    let resign: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Resign?")
                .typeface(20, .semibold)
            Text("\(winner) wins this game, and it counts in your record.")
                .typeface(16)
                .padding(.top, 14)
                .padding(.bottom, 20)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 0) {
                button("Cancel", color: Theme.text, weight: .regular, action: cancel)
                Theme.lines.frame(width: 1)
                button("Resign", color: Theme.alert, weight: .semibold, action: resign)
            }
            .frame(height: 48)
            .overlay(alignment: .top) { Theme.lines.frame(height: 1) }
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 20)
        .padding(.top, 23)
        .padding(.bottom, 8)
        .frame(maxWidth: 302)
        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 14))
        .padding(24)
    }

    private func button(_ title: String, color: Color, weight: Typeface.Weight,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .typeface(17, weight)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ResultSheet: View {
    let result: ResultSummary
    let rematch: () -> Void
    let done: () -> Void

    var body: some View {
        BottomSheet {
            Text(result.edition)
                .typeface(15)
                .foregroundStyle(Theme.secondaryText)
                .padding(.top, 8)
            Text(result.title)
                .typeface(52, .bold)
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .padding(.top, 17)
                .padding(.bottom, 18)
            Theme.lines.frame(height: 1)
            HStack(alignment: .lastTextBaseline) {
                score(result.leftName, result.leftScore, alignment: .leading)
                Spacer()
                if result.draws > 0 {
                    Text("\(result.draws) drawn")
                        .typeface(14)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                }
                score(result.rightName, result.rightScore, alignment: .trailing)
            }
            .padding(.top, 16)
            // A fixed height, so the button stays put whatever there is to say.
            Text(result.line ?? "")
                .typeface(16)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .frame(maxWidth: .infinity, minHeight: 139, maxHeight: 139, alignment: .topLeading)
            Button("Rematch", action: rematch).buttonStyle(MainButtonStyle())
            Button("Done", action: done)
                .buttonStyle(LinkButtonStyle())
                .frame(maxWidth: .infinity)
                .padding(.top, 19)
        }
    }

    private func score(_ name: String, _ value: Int, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(name.uppercased())
                .typeface(13)
                .tracking(2)
                .foregroundStyle(Theme.secondaryText)
            Text("\(value)")
                .typeface(48)
                .foregroundStyle(Theme.text)
        }
    }
}
