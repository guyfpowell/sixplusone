import Foundation
import Observation
import OSLog
import StoreKit

/// What the App Store says about the one purchase, "Get the other six".
protocol PurchaseStore: Sendable {
    /// The price as the person's store shows it, as shown by the App Store. Nil if it can't be reached.
    func price() async -> String?
    func purchase() async throws -> PurchaseOutcome
    /// Whether the purchase is held, including through Family Sharing.
    func isOwned() async -> Bool
    /// Asks the App Store for the person's purchases again. True if the purchase is held.
    func restore() async throws -> Bool
    /// Fires when the purchase is made, shared or refunded elsewhere.
    func changes() -> AsyncStream<Bool>
}

enum PurchaseOutcome: Equatable, Sendable {
    case purchased, pending, cancelled
}

/// The purchase as the screens see it.
@MainActor @Observable
final class Purchases {
    enum Phase: Equatable {
        case idle, purchasing, restoring
        /// Waiting for a parent's approval, or similar.
        case pending
        case failed
        /// A restore that found nothing.
        case nothingToRestore
    }

    static let productID = "com.sixplusone.app.othersix"

    private(set) var ownsAll: Bool
    private(set) var price: String?
    private(set) var phase = Phase.idle

    @ObservationIgnored private let store: any PurchaseStore
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private var listening: Task<Void, Never>?
    @ObservationIgnored private var retrying: Task<Void, Never>?
    @ObservationIgnored private let retryDelay: Duration
    private static let log = Logger(subsystem: "com.sixplusone.SixPlusOne", category: "purchases")

    init(store: any PurchaseStore, settings: AppSettings? = nil, retryDelay: Duration = .seconds(3)) {
        let settings = settings ?? AppSettings()
        self.retryDelay = retryDelay
        self.store = store
        self.settings = settings
        ownsAll = settings.ownsAll
    }

    /// The price to show, exactly as the App Store gave it. Nil until the store has answered:
    /// the app never shows a price of its own.
    var priceText: String? { price }

    /// Reads what is owned and starts listening for changes. Safe to call twice.
    /// If the price could not be loaded, keeps trying in the background until it can.
    func start() async {
        if listening == nil {
            let changes = store.changes()
            listening = Task { [weak self] in
                for await owned in changes { self?.set(owned) }
            }
        }
        async let owned = store.isOwned()
        async let price = store.price()
        let (isOwned, shown) = await (owned, price)
        set(isOwned)
        self.price = shown ?? self.price
        if self.price == nil { retryPrice() }
    }

    /// Asks the App Store for the price again, now and then, until it answers.
    func retryPrice() {
        guard price == nil, retrying == nil else { return }
        let delay = retryDelay
        retrying = Task { [weak self] in
            var wait = delay
            while !Task.isCancelled {
                try? await Task.sleep(for: wait)
                guard let self, self.price == nil else { break }
                if let shown = await self.store.price() { self.price = shown; break }
                wait = min(wait * 2, .seconds(30))
            }
            self?.retrying = nil
        }
    }

    func buy() async {
        guard phase != .purchasing, price != nil else { return }
        phase = .purchasing
        do {
            switch try await store.purchase() {
            case .purchased:
                set(true)
                phase = .idle
            case .pending: phase = .pending
            case .cancelled: phase = .idle
            }
        } catch {
            Self.log.error("Purchase failed: \(String(describing: error), privacy: .public)")
            phase = .failed
        }
    }

    func restore() async {
        guard phase != .restoring else { return }
        phase = .restoring
        do {
            let owned = try await store.restore()
            set(owned)
            phase = owned ? .idle : .nothingToRestore
        } catch {
            Self.log.error("Restore failed: \(String(describing: error), privacy: .public)")
            phase = .failed
        }
    }

    func dismissMessage() {
        if phase != .purchasing && phase != .restoring { phase = .idle }
    }

    /// What to tell the person after a purchase or a restore that did not finish.
    var message: String? {
        switch phase {
        case .pending: "Waiting for approval. The games will unlock when it comes through."
        case .failed: "That didn’t go through. Nothing has been charged."
        case .nothingToRestore: "There’s nothing to restore on this Apple Account."
        default: nil
        }
    }

    private func set(_ owned: Bool) {
        // An approval that comes through later (Ask to Buy) ends the waiting message.
        if owned && phase == .pending { phase = .idle }
        ownsAll = owned
        settings.ownsAll = owned
    }
}

/// Words that carry the price, which comes only from the App Store.
enum PriceWords {
    /// "Get all seven" with the price after it, or alone while there is no price.
    static func label(_ words: String, price: String?) -> String {
        price.map { "\(words), \($0)" } ?? words
    }

    /// "The other six are" and the price, or a sentence that needs no price.
    static func otherSixSentence(price: String?) -> String {
        price.map { "The other six are \($0)." } ?? "You can get the other six whenever you like."
    }

    /// "…, or get all seven for" and the price, or "…, or get all seven."
    static func orAllSeven(price: String?) -> String {
        "or get all seven" + (price.map { " for \($0)." } ?? ".")
    }
}

/// The real thing, on StoreKit 2.
struct AppStorePurchases: PurchaseStore {
    private static let log = Logger(subsystem: "com.sixplusone.SixPlusOne", category: "purchases")

    /// Nothing came back for the product ID: it is not on sale for this account or build.
    struct ProductNotFound: Error {}
    /// The App Store's signature on the purchase did not check out.
    struct Unverified: Error {}

    func price() async -> String? {
        do {
            let products = try await Product.products(for: [Purchases.productID])
            if products.isEmpty {
                Self.log.error("The App Store returned no product for \(Purchases.productID, privacy: .public)")
            }
            return products.first?.displayPrice
        } catch {
            Self.log.error("Loading the price failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    func purchase() async throws -> PurchaseOutcome {
        guard let product = try await Product.products(for: [Purchases.productID]).first else {
            throw ProductNotFound()
        }
        switch try await product.purchase() {
        case .success(let verification):
            guard case .verified(let transaction) = verification else { throw Unverified() }
            await transaction.finish()
            return .purchased
        case .pending: return .pending
        default: return .cancelled
        }
    }

    func isOwned() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if Self.grants(result) { return true }
        }
        return false
    }

    func restore() async throws -> Bool {
        try await AppStore.sync()
        return await isOwned()
    }

    func changes() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let task = Task {
                for await result in Transaction.updates {
                    if case .verified(let transaction) = result { await transaction.finish() }
                    continuation.yield(await isOwned())
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// A verified, unrevoked purchase of the product. Family members' shares count.
    private static func grants(_ result: VerificationResult<Transaction>) -> Bool {
        guard case .verified(let transaction) = result else { return false }
        return transaction.productID == Purchases.productID && transaction.revocationDate == nil
    }
}
