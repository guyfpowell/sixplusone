import SwiftUI

/// Words for the purchase page, which change with what is already owned.
enum PurchaseWords {
    private static let preferred = ["Draughts", "Checkers", "Reversi", "Hex", "Mancala",
                                    "Nine Men’s Morris", "Dots and Boxes", "Four in a Row"]

    /// How many games are on offer: seven before a One is kept, six after.
    static func count(_ access: Access, among editions: [EditionInfo]) -> Int {
        editions.filter { !access.isOwned($0.number) }.count
    }

    static func headline(count: Int) -> String {
        "\(ResultSummary.words(count).capitalized) \(count == 7 ? "games" : "more games"), yours for good."
    }

    /// "Draughts, Reversi, Hex and three more classics, each made in its own material."
    static func blurb(on offer: [EditionInfo]) -> String {
        let names = offer.map(\.name)
        let shown = preferred.filter(names.contains).prefix(3)
        let rest = names.count - shown.count
        return "\(shown.joined(separator: ", ")) and \(ResultSummary.words(rest)) more classics, each made in its own material."
    }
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
                        Text(PurchaseWords.blurb(on: offer))
                        Text("Play each other across the table, or take on the computer at three levels.")
                        Text("One payment. No ads, no subscription, and it’s shared with your family.")
                    }
                    .font(Typeface.font(20)).lineSpacing(5)
                    .foregroundStyle(Theme.text)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 34)
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            VStack(spacing: 0) {
                if purchases.priceText == nil {
                    Text("Can’t reach the App Store just now. Trying again…")
                        .typeface(15).foregroundStyle(Theme.secondaryText).padding(.bottom, 10)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let message = purchases.message {
                    Text(message).typeface(15).foregroundStyle(Theme.secondaryText).padding(.bottom, 10)
                        .multilineTextAlignment(.center)
                }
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
            .padding(.horizontal, 24).padding(.bottom, 12)
            .frame(maxWidth: 560)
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
}
