import SwiftUI

/// Tells the app model whether the iPhone Duo is closed, from the hinge status the system reports.
/// A device without a hinge reports none, so nothing else is ever closed.
struct ReportsHinge: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, context in
                model.isDuoClosed = context.hinge?.status == .closed
            }
        } else {
            content
        }
    }
}
