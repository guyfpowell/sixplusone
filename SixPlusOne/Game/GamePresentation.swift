import SwiftData
import SwiftUI
import UIKit

/// Which screens may turn: iPad and the inside screen of the open iPhone Duo.
/// Info.plist holds iPhone to portrait. On iOS 27, where the Duo exists, the scene
/// delegate replaces that for the open Duo. (SwiftUI's own app delegate does not
/// pass the older per-window call on, so that route cannot be used.)
enum Rotation {
    /// The inside screen is 669 points across. No other iPhone screen reaches 600.
    static func isAllowed(idiom: UIUserInterfaceIdiom, screen: CGSize) -> Bool {
        idiom == .pad || min(screen.width, screen.height) >= 600
    }

    /// The closed iPhone Duo's outside screen: wider than any single-screen iPhone (the widest
    /// is 440 points) and narrower than the inside. Games are played on the inside screen only.
    static func isClosedDuo(idiom: UIUserInterfaceIdiom, screen: CGSize) -> Bool {
        idiom == .phone && (450..<600).contains(min(screen.width, screen.height))
    }

    static func isAllowed(in scene: UIWindowScene?) -> Bool {
        let scene = scene ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return isAllowed(idiom: UIDevice.current.userInterfaceIdiom, screen: scene?.screen.bounds.size ?? .zero)
    }

    static func orientations(in scene: UIWindowScene?) -> UIInterfaceOrientationMask {
        isAllowed(in: scene) ? .all : .portrait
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
    @available(iOS 27.0, *)
    func supportedInterfaceOrientations(for windowScene: UIWindowScene) -> UIInterfaceOrientationMask {
        Rotation.orientations(in: windowScene)
    }
}

/// Keeps a game in the orientation it started in (TN3192). Screens outside a game
/// are untouched and rotate freely. Before iOS 26 iPadOS offers no way to do this
/// without giving up resizable windows.
final class GameHostingController<Content: View>: UIHostingController<Content> {
    private var hasAppeared = false
    private var wasAllowed: Bool?

    private var scene: UIWindowScene? { viewIfLoaded?.window?.windowScene }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        Rotation.orientations(in: scene)
    }

    override var prefersInterfaceOrientationLocked: Bool {
        hasAppeared && Rotation.isAllowed(in: scene)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hasAppeared = true
        update()
    }

    /// Folding or unfolding mid-game changes what is allowed.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if wasAllowed != Rotation.isAllowed(in: scene) { update() }
    }

    private func update() {
        wasAllowed = Rotation.isAllowed(in: scene)
        setNeedsUpdateOfSupportedInterfaceOrientations()
        if #available(iOS 26.0, *) {
            setNeedsUpdateOfPrefersInterfaceOrientationLocked()
        }
    }
}

/// Puts a game up full screen from UIKit, so that its controller decides the lock.
struct GamePresenter<Item: Identifiable, Content: View>: UIViewControllerRepresentable {
    /// A value, not a binding: the view that owns it must read it, or it is not redrawn when the game ends.
    let item: Item?
    @ViewBuilder let content: (Item) -> Content

    final class Coordinator {
        weak var presented: UIViewController?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> UIViewController { UIViewController() }

    func updateUIViewController(_ anchor: UIViewController, context: Context) {
        if let item, context.coordinator.presented == nil {
            let host = GameHostingController(rootView: content(item))
            host.modalPresentationStyle = .fullScreen
            host.modalTransitionStyle = .crossDissolve
            context.coordinator.presented = host
            // Presenting during a view update is not allowed.
            DispatchQueue.main.async { anchor.present(host, animated: true) }
        } else if item == nil, let presented = context.coordinator.presented {
            context.coordinator.presented = nil
            DispatchQueue.main.async { presented.dismiss(animated: true) }
        }
    }
}

/// Looks after the window: on iPad it can be made no smaller than the iPhone SE,
/// and folding or unfolding an iPhone Duo changes whether it may turn.
struct WindowSetup: UIViewRepresentable {
    static let minimumSize = CGSize(width: 375, height: 667)

    final class Probe: UIView {
        private var wasAllowed: Bool?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            window?.windowScene?.sizeRestrictions?.minimumSize = WindowSetup.minimumSize
            update()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            update()
        }

        private func update() {
            guard let window else { return }
            let isAllowed = Rotation.isAllowed(in: window.windowScene)
            guard isAllowed != wasAllowed else { return }
            wasAllowed = isAllowed
            window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
    }

    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ view: Probe, context: Context) {}
}
