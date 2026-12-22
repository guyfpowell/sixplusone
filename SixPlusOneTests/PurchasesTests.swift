import Foundation
import Testing
@testable import SixPlusOne

/// A store that answers as told.
fileprivate final class FakeStore: PurchaseStore, @unchecked Sendable {
    var priceText: String? = "£2.99"
    var owned = false
    var outcome: PurchaseOutcome = .purchased
    var purchaseError: Error?
    var restoreOwned = false
    var restoreError: Error?
    private(set) var purchaseCalls = 0
    let stream: AsyncStream<Bool>
    private let continuation: AsyncStream<Bool>.Continuation

    struct Failure: Error {}

    init() {
        (stream, continuation) = AsyncStream<Bool>.makeStream()
    }

    func price() async -> String? { priceText }
    func isOwned() async -> Bool { owned }
    func changes() -> AsyncStream<Bool> { stream }
    func send(_ owned: Bool) { continuation.yield(owned) }

    func purchase() async throws -> PurchaseOutcome {
        purchaseCalls += 1
        if let purchaseError { throw purchaseError }
        return outcome
    }

    func restore() async throws -> Bool {
        if let restoreError { throw restoreError }
        return restoreOwned
    }
}

@MainActor
struct PurchasesTests {
    fileprivate let fake = FakeStore()
    let settings: AppSettings
    let suite = "PurchasesTests-\(UUID().uuidString)"

    init() {
        settings = AppSettings(defaults: UserDefaults(suiteName: suite)!)
    }

    private func make() -> Purchases { Purchases(store: fake, settings: settings) }

    @Test func nothingIsOwnedToBeginWithAndTheFallbackPriceShows() {
        let purchases = make()
        #expect(!purchases.ownsAll)
        #expect(purchases.priceText == "£2.99")
        #expect(purchases.phase == .idle && purchases.message == nil)
    }

    @Test func startReadsWhatIsOwnedAndThePriceInThePersonsCurrency() async {
        fake.owned = true
        fake.priceText = "$2.99"
        let purchases = make()
        await purchases.start()
        #expect(purchases.ownsAll)
        #expect(purchases.priceText == "$2.99")
        #expect(settings.ownsAll, "kept for a launch without a connection")
        #expect(make().ownsAll, "and read back at the next launch")
    }

    @Test func aMissingPriceKeepsTheOneAlreadyKnown() async {
        let purchases = make()
        await purchases.start()
        fake.priceText = nil
        await purchases.start()
        #expect(purchases.price == "£2.99")
    }

    @Test func buyingUnlocksEverything() async {
        let purchases = make()
        await purchases.buy()
        #expect(purchases.ownsAll && purchases.phase == .idle)
        #expect(settings.ownsAll)
        #expect(fake.purchaseCalls == 1)
    }

    @Test func cancellingChangesNothingAndSaysNothing() async {
        fake.outcome = .cancelled
        let purchases = make()
        await purchases.buy()
        #expect(!purchases.ownsAll && purchases.phase == .idle && purchases.message == nil)
    }

    @Test func aPurchaseWaitingForApprovalSaysSo() async {
        fake.outcome = .pending
        let purchases = make()
        await purchases.buy()
        #expect(!purchases.ownsAll && purchases.phase == .pending)
        #expect(purchases.message == "Waiting for approval. The games will unlock when it comes through.")
        purchases.dismissMessage()
        #expect(purchases.message == nil)
    }

    @Test func aFailedPurchaseSaysNothingWasCharged() async {
        fake.purchaseError = FakeStore.Failure()
        let purchases = make()
        await purchases.buy()
        #expect(!purchases.ownsAll && purchases.phase == .failed)
        #expect(purchases.message == "That didn’t go through. Nothing has been charged.")
    }

    @Test func restoringFindsThePurchase() async {
        fake.restoreOwned = true
        let purchases = make()
        await purchases.restore()
        #expect(purchases.ownsAll && purchases.phase == .idle)
    }

    @Test func restoringWithNothingToFindSaysSo() async {
        let purchases = make()
        await purchases.restore()
        #expect(!purchases.ownsAll && purchases.phase == .nothingToRestore)
        #expect(purchases.message == "There’s nothing to restore on this Apple Account.")
    }

    @Test func aRestoreThatCannotReachTheStoreFails() async {
        fake.restoreError = FakeStore.Failure()
        let purchases = make()
        await purchases.restore()
        #expect(purchases.phase == .failed)
    }

    @Test func aPurchaseMadeElsewhereOrSharedByFamilyArrivesByItself() async throws {
        let purchases = make()
        await purchases.start()
        #expect(!purchases.ownsAll)
        fake.send(true)
        for _ in 0..<50 where !purchases.ownsAll { try await Task.sleep(for: .milliseconds(20)) }
        #expect(purchases.ownsAll)
        fake.send(false)
        for _ in 0..<50 where purchases.ownsAll { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!purchases.ownsAll, "a refund takes it away")
    }

    @Test func theProductIsTheOneInTheListing() {
        #expect(Purchases.productID == "com.sixplusone.app.othersix")
    }
}
