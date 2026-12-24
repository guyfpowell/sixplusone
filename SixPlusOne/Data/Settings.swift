import SixPlusOneEngine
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

/// Settings kept on this device.
struct AppSettings {
    enum Key {
        static let appearance = "appearance"
        static let firstMove = "firstMove"
        static let syncWithICloud = "syncWithICloud"
        static let sounds = "sounds"
        static let haptics = "haptics"
        static let ownsAll = "ownsAll"
        static let tableMode = "tableMode"
        static let level = "level"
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

    var sounds: Bool {
        get { defaults.object(forKey: Key.sounds) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Key.sounds) }
    }

    var haptics: Bool {
        get { defaults.object(forKey: Key.haptics) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Key.haptics) }
    }

    /// Table or Pass, as last chosen.
    var isTable: Bool {
        get { defaults.object(forKey: Key.tableMode) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Key.tableMode) }
    }

    /// The computer's level, as last chosen.
    var level: Level {
        get { defaults.string(forKey: Key.level).flatMap(Level.init) ?? .medium }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Key.level) }
    }

    /// What the App Store last said, so that a launch without a connection still knows.
    var ownsAll: Bool {
        get { defaults.bool(forKey: Key.ownsAll) }
        nonmutating set { defaults.set(newValue, forKey: Key.ownsAll) }
    }
}
