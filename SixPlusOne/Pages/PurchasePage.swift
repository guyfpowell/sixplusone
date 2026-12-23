import SwiftUI

/// Words for the purchase page, which change with what is already owned.
enum PurchaseWords {
    /// How many games are on offer: seven before a One is kept, six after.
    static func count(_ access: Access, among editions: [EditionInfo]) -> Int {
        editions.filter { !access.isOwned($0.number) }.count
    }

    static func headline(count: Int) -> String {
        count == 7 ? "Get all seven" : "Get the other six"
    }

    /// Under the shelf, each on its own line.
    static let lines = [
        "Just good games. No ads, no coins, no subscription.",
        "Play with friends and family.",
        "Table mode or pass and play.",
        "Play the computer when there’s no one around.",
        "Pay once and share them with your family.",
    ]
}

/// Get the other six, screen 57.
struct PurchasePage: View {
    let access: Access
    /// The Done button: closes this page and nothing else.
    let done: () -> Void
    /// What happens when the purchase goes through. By default the page just closes.
    var completed: (() -> Void)?

    @Environment(AppModel.self) private var model

    var body: some View {
        let offer = EditionInfo.all().filter { !access.isOwned($0.number) }
        let purchases = model.purchases
        VStack(spacing: 0) {
            PageHeader(title: nil, done: done).padding(.horizontal, 24).padding(.top, 20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            // One column that scrolls when it is taller than the screen. A message that
            // appears pushes the button down rather than squeezing the text above it.
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(PurchaseWords.headline(count: offer.count))
                            .font(Typeface.font(38, .bold)).lineSpacing(2)
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 36)
                        ShelfView(editions: offer, locked: [], select: { _ in })
                            .frame(height: 280)
                            .allowsHitTesting(false)
                            .padding(.top, 28)
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(PurchaseWords.lines, id: \.self) { Text($0) }
                        }
                        .font(Typeface.font(20)).lineSpacing(5)
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 34)
                        Spacer(minLength: 24)
                        buyBlock(purchases)
                    }
                    .padding(.horizontal, 24).padding(.bottom, 12)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground.ignoresSafeArea())
        // Bought, or restored: nothing left to offer.
        .onChange(of: purchases.ownsAll) { _, owned in
            if owned { (completed ?? done)() }
        }
        .onDisappear { purchases.dismissMessage() }
        .task { await purchases.start() }
    }

    /// What is wrong, if anything, then the price to tap and Restore Purchases.
    private func buyBlock(_ purchases: Purchases) -> some View {
        VStack(spacing: 0) {
            if purchases.priceText == nil {
                note("Can’t load the price yet. Trying again…")
            }
            if let message = purchases.message { note(message) }
            Button {
                Task { await purchases.buy() }
            } label: {
                Text(purchases.phase == .purchasing ? "…" : purchases.priceText ?? "Getting the price…")
            }
            .buttonStyle(MainButtonStyle())
            .disabled(purchases.priceText == nil
                      || purchases.phase == .purchasing || purchases.phase == .restoring)
            Button("Restore Purchases") { Task { await purchases.restore() } }
                .buttonStyle(LinkButtonStyle(size: 18))
                .padding(.top, 8)
        }
    }

    private func note(_ text: String) -> some View {
        // A plain font: these wrap, and the shrunken line box of `typeface` is for single lines.
        Text(text)
            .font(Typeface.font(15)).foregroundStyle(Theme.secondaryText)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 10)
    }
}
