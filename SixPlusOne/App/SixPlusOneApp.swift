import SwiftData
import SwiftUI
import UIKit

@main
struct SixPlusOneApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel.live()
    @AppStorage(AppSettings.Key.appearance) private var appearance = Appearance.automatic

    init() { SegmentedControl.setUp() }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .id(model.generation)
                .followsHinge { model.isDuoClosed = $0 }
                .environment(model)
                .modelContainer(model.container)
                .preferredColorScheme(appearance.colorScheme)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// An iPhone SE screen: the smallest the window can be made on iPad.
    static let minimumSize = CGSize(width: 375, height: 667)

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        // There are no size restrictions where windows can't be resized.
        (scene as? UIWindowScene)?.sizeRestrictions?.minimumSize = Self.minimumSize
    }
}

private extension View {
    /// Reports whether an iPhone Duo is closed. Every other device has no hinge, and is never closed.
    @ViewBuilder func followsHinge(_ report: @escaping (Bool) -> Void) -> some View {
        if #available(iOS 27.1, *) {
            onHingeChange { _, new in report(new.hinge?.status == .closed) }
        } else {
            self
        }
    }
}
