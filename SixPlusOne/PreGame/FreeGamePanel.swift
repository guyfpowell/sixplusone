import SwiftUI

/// The ways out of the sheet shown when a free game is over. Each of them ends the game
/// and returns to the home screen, where the edition shows as kept or as locked.
struct FreeGameExits {
    let keepAsOne: () -> Void
    let leave: () -> Void

    /// "Keep [game] as your One": the game is yours, free, on the home screen.
    func keep() {
        keepAsOne()
        leave()
    }

    /// "Get all seven" went through: all seven are unlocked on the home screen.
    func bought() { leave() }
}

/// What is said when a free game has been used: at the end of the game (screen 55),
/// when its spine is tapped later (16), and the plain question before the One is kept (56).
struct FreeGamePanel: View {
    enum Context: Equatable {
        case atHome
        /// "Alex wins".
        case afterGame(title: String)
    }

    let edition: EditionInfo
    let access: Access
    let price: String?
    let context: Context
    let keep: () -> Void
    let buy: () -> Void
    var done: (() -> Void)?

    @State private var confirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if confirming { confirm } else { message }
        }
        .foregroundStyle(Theme.text)
    }

    private var name: String { edition.name }

    private var message: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch context {
            case .atHome:
                Text(edition.title).typeface(17).foregroundStyle(Theme.secondaryText).padding(.top, 8)
                Text("You’ve played your free game of \(name).")
                    .font(Typeface.font(34, .bold)).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 22)
                Text(access.canKeepAsOne(edition.number)
                     ? "Keep it as your One and it’s always free, \(PriceWords.orAllSeven(price: price))"
                     : PriceWords.otherSixSentence(price: price))
                    .font(Typeface.font(21)).lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 18)
            case .afterGame(let title):
                Text(edition.title).typeface(17).foregroundStyle(Theme.secondaryText).padding(.top, 8)
                Text(title).typeface(56, .bold).lineLimit(1).minimumScaleFactor(0.35).padding(.top, 14)
                Text("That was your free game of \(name).")
                    .typeface(21).padding(.top, 16)
            }
            Spacer(minLength: 28)
            if access.canKeepAsOne(edition.number) {
                Button("Keep \(name) as your One") { confirming = true }
                    .buttonStyle(MainButtonStyle())
                Button(PriceWords.label("Get all seven", price: price), action: buy)
                    .buttonStyle(LinkButtonStyle(size: 18))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)
            } else {
                Button(PriceWords.label("Get the other six", price: price), action: buy)
                    .buttonStyle(MainButtonStyle())
            }
            if let done {
                Button("Done", action: done)
                    .buttonStyle(QuietButtonStyle(alignment: .center))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
            }
        }
    }

    private var confirm: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Keep \(name) as your One?")
                .font(Typeface.font(34, .bold)).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 22)
            Text("It’s the only game you can play free. You can’t change it later. \(PriceWords.otherSixSentence(price: price))")
                .font(Typeface.font(21)).lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 18)
            Spacer(minLength: 28)
            Button("Keep \(name)", action: keep).buttonStyle(MainButtonStyle())
            Button("Not now") { confirming = false }
                .buttonStyle(LinkButtonStyle(size: 18))
                .frame(maxWidth: .infinity)
                .padding(.top, 16)
        }
    }
}

/// The free-game panel as a sheet over the home screen.
struct FreeGameOverSheet: View {
    let edition: EditionInfo
    let access: Access
    let price: String?
    let keep: () -> Void
    let buy: () -> Void

    /// As tall as the panel, so the sheet is too, whatever the screen.
    @State private var height: CGFloat = 440
    @State private var bottomInset: CGFloat = 0

    var body: some View {
        ScrollView {
            FreeGamePanel(edition: edition, access: access, price: price, context: .atHome, keep: keep, buy: buy)
                .frame(minHeight: 400)
                .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 16)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .background(Theme.sheet.ignoresSafeArea())
        .presentationDetents([.height(height + bottomInset)])
    }
}

/// The sheet over the board when a free game has finished.
struct FreeGameEndSheet: View {
    let edition: EditionInfo
    let access: Access
    let price: String?
    let title: String
    let keep: () -> Void
    let buy: () -> Void
    let done: () -> Void

    var body: some View {
        BottomSheet {
            FreeGamePanel(edition: edition, access: access, price: price,
                          context: .afterGame(title: title), keep: keep, buy: buy, done: done)
                .frame(minHeight: 400)
        }
    }
}
