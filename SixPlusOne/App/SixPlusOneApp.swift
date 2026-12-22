import SwiftData
import SwiftUI

@main
struct SixPlusOneApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    private let container = Store.appContainer()
    @AppStorage(AppSettings.Key.appearance) private var appearance = Appearance.automatic

    var body: some Scene {
        WindowGroup {
            EditionSelectorView()
                .preferredColorScheme(appearance.colorScheme)
                .background(WindowSetup())
        }
        .modelContainer(container)
    }
}
