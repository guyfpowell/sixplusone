import SwiftData
import SwiftUI

@main
struct SixPlusOneApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = AppModel.live()
    @AppStorage(AppSettings.Key.appearance) private var appearance = Appearance.automatic

    var body: some Scene {
        WindowGroup {
            HomeView()
                .id(model.generation)
                .environment(model)
                .modelContainer(model.container)
                .preferredColorScheme(appearance.colorScheme)
                .background(WindowSetup())
                .modifier(ReportsHinge(model: model))
        }
    }
}
