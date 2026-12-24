import SwiftUI
import UIKit

/// Apple's request to keep the screen the way it is, for as long as this is on screen.
/// Earlier versions than iOS 26 have no such request.
struct OrientationLock: UIViewControllerRepresentable {
    let isLocked: Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.isLocked = isLocked
    }

    final class Controller: UIViewController {
        var isLocked = false {
            didSet {
                if #available(iOS 26.0, *), isLocked != oldValue {
                    setNeedsUpdateOfPrefersInterfaceOrientationLocked()
                }
            }
        }

        @available(iOS 26.0, *)
        override var prefersInterfaceOrientationLocked: Bool { isLocked }
    }
}
