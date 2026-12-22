import AudioToolbox
import UIKit

/// The quiet sound and tap that go with a piece being played and a game being won.
protocol Feedback {
    func played()
    func won()
}

struct SystemFeedback: Feedback {
    /// "Tock" and "Fanfare": built-in sounds, nothing bundled.
    static let playedSound: SystemSoundID = 1104
    static let wonSound: SystemSoundID = 1025

    var settings = AppSettings()

    func played() {
        if settings.sounds { AudioServicesPlaySystemSound(Self.playedSound) }
        if settings.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    }

    func won() {
        if settings.sounds { AudioServicesPlaySystemSound(Self.wonSound) }
        if settings.haptics { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    }
}
