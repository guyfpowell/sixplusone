import SwiftUI

/// What a closed iPhone Duo shows while a game is on. The game is still running underneath.
struct OpenToKeepPlaying: View {
    let edition: EditionInfo
    let names: String
    let note: String
    let done: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                EditionPlate(edition: edition, caption: names).frame(height: 175)
                Text("Open to keep playing.")
                    .font(Typeface.font(34, .bold)).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 28)
                if !note.isEmpty {
                    Text(note)
                        .font(Typeface.font(18)).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding(.horizontal, 24).padding(.top, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .titleBar(leading: BarButton(title: "Done", action: done))
    }
}
