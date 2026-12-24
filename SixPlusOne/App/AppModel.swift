import Observation
import SwiftData
import SwiftUI

/// What the whole app shares: the store, the purchase and the settings.
@MainActor @Observable
final class AppModel {
    private(set) var container: ModelContainer
    /// Changes when the store is reopened, so that every screen is rebuilt on the new one.
    private(set) var generation = 0
    let purchases: Purchases
    let settings: AppSettings
    /// An iPhone Duo, closed. It decides which screen shows, never how one is laid out.
    var isDuoClosed = false

    @ObservationIgnored private let makeContainer: @MainActor (Bool) throws -> ModelContainer

    init(
        settings: AppSettings? = nil,
        purchases: Purchases? = nil,
        makeContainer: (@MainActor (Bool) throws -> ModelContainer)? = nil
    ) {
        let settings = settings ?? AppSettings()
        let makeContainer: @MainActor (Bool) throws -> ModelContainer = makeContainer ?? { sync in
            try Store.container(Store.configuration(sync: sync))
        }
        self.settings = settings
        self.purchases = purchases ?? Purchases(store: AppStorePurchases(), settings: settings)
        self.makeContainer = makeContainer
        do {
            container = try makeContainer(settings.syncWithICloud)
        } catch {
            fatalError("Could not open the store: \(error)")
        }
    }

    /// The app as the person's device runs it. Tests get an empty store that never reaches iCloud.
    static func live() -> AppModel {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return AppModel(makeContainer: { _ in try Store.inMemory() })
        }
        return AppModel()
    }

    /// Switches iCloud sync on or off now, on the same file, so nothing is lost or moved.
    /// If the store can't be reopened, the old one stays and the setting goes back.
    @discardableResult
    func setSync(_ on: Bool) -> Bool {
        guard on != settings.syncWithICloud else { return true }
        do {
            let reopened = try makeContainer(on)
            settings.syncWithICloud = on
            container = reopened
            generation += 1
            return true
        } catch {
            return false
        }
    }

    func library(_ context: ModelContext) -> Library {
        Library(context: context)
    }
}
