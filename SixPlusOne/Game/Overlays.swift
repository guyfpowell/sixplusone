import SwiftUI

/// The sheet over the board.
enum Overlay: String, Identifiable {
    case menu, rules, result

    var id: String { rawValue }
}

/// What happens once the sheet over the board has closed.
enum NextStep {
    case rules, resign, purchase, leave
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

struct ResultSheet: View {
    let result: ResultSummary
    let rematch: () -> Void
    let done: () -> Void

    var body: some View {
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
        // A plain font: a reason can run to two lines.
        Text(result.line ?? "")
            .font(Typeface.font(16))
            .foregroundStyle(Theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
            .frame(maxWidth: .infinity, minHeight: 110, maxHeight: 110, alignment: .topLeading)
        Button("Rematch", action: rematch).buttonStyle(MainButtonStyle())
        Button("Done", action: done)
            .buttonStyle(LinkButtonStyle())
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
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
