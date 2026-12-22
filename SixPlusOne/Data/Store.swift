import Foundation
import SwiftData

enum Store {
    static let cloudContainer = "iCloud.com.sixplusone.SixPlusOne"
    static let schema = Schema([Player.self, GameLogEntry.self, SavedGame.self, Ownership.self])

    /// Sync on or off uses the same file, so switching never loses or moves anything.
    static func configuration(sync: Bool, url: URL? = nil) -> ModelConfiguration {
        let database: ModelConfiguration.CloudKitDatabase = sync ? .private(cloudContainer) : .none
        if let url {
            return ModelConfiguration(schema: schema, url: url, cloudKitDatabase: database)
        }
        return ModelConfiguration(schema: schema, cloudKitDatabase: database)
    }

    static func container(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: [configuration])
    }

    static func inMemory() throws -> ModelContainer {
        try container(ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    /// The app's store. Tests get an empty one that never reaches iCloud.
    static func appContainer(settings: AppSettings = AppSettings()) -> ModelContainer {
        do {
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
                return try inMemory()
            }
            return try container(configuration(sync: settings.syncWithICloud))
        } catch {
            fatalError("Could not open the store: \(error)")
        }
    }
}
