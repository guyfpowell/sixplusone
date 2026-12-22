import SwiftUI

enum Appearance: String, CaseIterable {
    case automatic, light, dark

    var colorScheme: ColorScheme? {
        switch self {
        case .automatic: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum FirstMove: String, CaseIterable {
    case takeTurns, random
}

/// Settings kept on this device. The Settings screen arrives in Step 8.
struct AppSettings {
    enum Key {
        static let appearance = "appearance"
        static let firstMove = "firstMove"
        static let syncWithICloud = "syncWithICloud"
    }

    var defaults: UserDefaults = .standard

    var appearance: Appearance {
        get { defaults.string(forKey: Key.appearance).flatMap(Appearance.init) ?? .automatic }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.appearance) }
    }

    var firstMove: FirstMove {
        get { defaults.string(forKey: Key.firstMove).flatMap(FirstMove.init) ?? .takeTurns }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.firstMove) }
    }

    /// On unless switched off. Takes effect when the store is next opened.
    var syncWithICloud: Bool {
        get { defaults.object(forKey: Key.syncWithICloud) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Key.syncWithICloud) }
    }
}
