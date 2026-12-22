import Foundation
import Observation
import StoreKit

/// What the App Store says about the one purchase, "Get the other six".
protocol PurchaseStore: Sendable {
    /// The price as the person's store shows it, such as "£2.99". Nil if it can't be reached.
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

    init(store: any PurchaseStore, settings: AppSettings? = nil) {
        let settings = settings ?? AppSettings()
        self.store = store
        self.settings = settings
        ownsAll = settings.ownsAll
    }

    /// The price to show on a button, with a fallback until the store has answered.
    var priceText: String { price ?? "£2.99" }

    /// Reads what is owned and starts listening for changes. Safe to call twice.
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
    }

    func buy() async {
        guard phase != .purchasing else { return }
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
        ownsAll = owned
        settings.ownsAll = owned
    }
}

/// The real thing, on StoreKit 2.
struct AppStorePurchases: PurchaseStore {
    func price() async -> String? {
        try? await Product.products(for: [Purchases.productID]).first?.displayPrice
    }

    func purchase() async throws -> PurchaseOutcome {
        guard let product = try await Product.products(for: [Purchases.productID]).first else {
            throw StoreKitError.unknown
        }
        switch try await product.purchase() {
        case .success(let verification):
            guard case .verified(let transaction) = verification else { throw StoreKitError.unknown }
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
