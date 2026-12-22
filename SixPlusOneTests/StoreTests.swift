import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import SixPlusOne

struct StoreTests {
    /// CloudKit refuses a model that breaks these, and only says so on a device.
    @Test func everyModelFollowsTheCloudKitRules() {
        #expect(Store.schema.entities.count == 3)
        for entity in Store.schema.entities {
            #expect(entity.uniquenessConstraints.isEmpty, "\(entity.name)")
            #expect(entity.relationships.isEmpty, "\(entity.name)")
            for attribute in entity.attributes {
                #expect(!attribute.isUnique, "\(entity.name).\(attribute.name)")
                #expect(attribute.isOptional || attribute.defaultValue != nil, "\(entity.name).\(attribute.name)")
            }
        }
    }

    @Test func syncOnAndOffShareOneFile() {
        let on = Store.configuration(sync: true)
        let off = Store.configuration(sync: false)
        #expect(on.url == off.url)
        #expect(on.cloudKitContainerIdentifier == Store.cloudContainer)
        #expect(off.cloudKitContainerIdentifier == nil)
    }

    @Test func whatIsSavedIsThereWhenTheStoreReopens() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let configuration = Store.configuration(sync: false, url: folder.appending(path: "test.store"))
        do {
            let library = Library(context: ModelContext(try Store.container(configuration)))
            try library.addPlayer("Eva")
        }
        let library = Library(context: ModelContext(try Store.container(configuration)))
        #expect(library.players().map(\.name) == ["Eva"])
    }

    @Test func theAppUsesAnEmptyStoreUnderTest() throws {
        let container = Store.appContainer()
        #expect(container.configurations.allSatisfy { $0.cloudKitContainerIdentifier == nil })
    }

    @Test func settingsHaveDefaultsAndAreKept() throws {
        let suite = "SettingsTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        #expect(settings.appearance == .automatic)
        #expect(settings.firstMove == .takeTurns)
        #expect(settings.syncWithICloud)

        settings.appearance = .dark
        settings.firstMove = .random
        settings.syncWithICloud = false
        let again = AppSettings(defaults: defaults)
        #expect(again.appearance == .dark)
        #expect(again.firstMove == .random)
        #expect(!again.syncWithICloud)
        #expect(Appearance.allCases.map(\.colorScheme) == [nil, .light, .dark])
    }
}
