import SwiftUI

/// Shown over a game while the iPhone Duo is closed. The game underneath carries on as it was.
struct OpenToKeepPlaying: View {
    let edition: EditionInfo
    let names: String
    let note: String
    let done: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let margin: CGFloat = proxy.size.width <= 375 ? 28 : 34
            VStack(alignment: .leading, spacing: 0) {
                PageHeader(title: nil, done: done)
                    .padding(.top, 20)
                ZStack {
                    BoardSurface(material: edition.material, outline: RoundedRectangle(cornerRadius: 6))
                    VStack {
                        HStack(alignment: .top) {
                            Text(names.uppercased())
                                .typeface(14).tracking(2.4)
                                .foregroundStyle(edition.material.labelColor.opacity(0.85))
                            Spacer()
                            Text("\(edition.number)")
                                .font(Typeface.font(110, .bold))
                                .foregroundStyle(edition.material.labelColor)
                                .padding(.top, -10)
                        }
                        Spacer(minLength: 0)
                        HStack {
                            Text(edition.name).typeface(34, .bold)
                                .lineLimit(1).minimumScaleFactor(0.5)
                                .foregroundStyle(edition.material.labelColor)
                            Spacer()
                        }
                    }
                    .padding(.horizontal, 22).padding(.vertical, 18)
                }
                .frame(height: 175)
                .padding(.top, 30)
                Text("Open to keep playing.")
                    .typeface(34, .bold).foregroundStyle(Theme.text)
                    .padding(.top, 40)
                if !note.isEmpty {
                    Text(note)
                        .typeface(18).foregroundStyle(Theme.secondaryText)
                        .padding(.top, 10)
                }
                Spacer()
            }
            .padding(.horizontal, margin)
        }
        .background(Theme.ground.ignoresSafeArea())
    }
}
