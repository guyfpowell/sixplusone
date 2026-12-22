import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }

    static func adaptive(_ light: UIColor, _ dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
}

enum Theme {
    static let ground = Color(uiColor: .adaptive(UIColor(hex: 0xEFEBE2), UIColor(hex: 0x1C1916)))
    static let sheet = Color(uiColor: .adaptive(UIColor(hex: 0xF7F4EE), UIColor(hex: 0x262220)))
    static let text = Color(uiColor: .adaptive(UIColor(hex: 0x1E1A16), UIColor(hex: 0xEDE3CC)))
    static let secondaryText = Color(uiColor: .adaptive(UIColor(hex: 0x4A4239), UIColor(hex: 0xB9AE98)))
    static let alert = Color(uiColor: .adaptive(UIColor(hex: 0xA42818), UIColor(hex: 0xE0745F)))
    static let lines = Color(uiColor: .adaptive(UIColor(hex: 0x1E1A16, alpha: 0.18), UIColor(hex: 0xEDE3CC, alpha: 0.18)))
    static let dimming = Color(uiColor: .adaptive(UIColor(hex: 0x1E1A16, alpha: 0.4), UIColor(hex: 0x000000, alpha: 0.55)))

    static let ink = Color(uiColor: UIColor(hex: 0x171513))
    static let bone = Color(uiColor: UIColor(hex: 0xECE4D3))
    /// The brass of the Mancala board, the dark-mode edges and the icon: the average of its texture.
    static let brass = Color(uiColor: UIColor(hex: 0xD3B271))
    /// A thin edge, so that the brass shows on the light ground too.
    static let brassEdge = Color(uiColor: UIColor(hex: 0x8A6F35, alpha: 0.7))

    static let buttonFill = Color(uiColor: .adaptive(UIColor(hex: 0x171513), UIColor(hex: 0xECE4D3)))
    static let buttonText = Color(uiColor: .adaptive(UIColor(hex: 0xECE4D3), UIColor(hex: 0x1E1A16)))
}

/// Bodoni Moda, the only typeface.
enum Typeface {
    static let name = "BodoniModa-Regular"

    enum Weight: CGFloat {
        case regular = 400, medium = 500, semibold = 600, bold = 700
    }

    private static let weightAxis = 0x7767_6874 // 'wght'
    private static let opticalAxis = 0x6F70_737A // 'opsz'
    /// One cut at every size: the sturdier one, closest to the hairlines in the screens.
    private static let opticalSize: CGFloat = 11

    static func uiFont(_ size: CGFloat, _ weight: Weight = .regular) -> UIFont {
        let variation = UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let descriptor = UIFontDescriptor(fontAttributes: [
            .name: name,
            variation: [weightAxis: weight.rawValue, opticalAxis: opticalSize],
        ])
        return UIFont(descriptor: descriptor, size: size)
    }

    static func font(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        Font(uiFont(size, weight) as CTFont)
    }
}

extension View {
    /// The typeface in a line box the height of the one the screens are spaced with.
    /// Bodoni Moda's own is over a third taller, which would push everything apart.
    func typeface(_ size: CGFloat, _ weight: Typeface.Weight = .regular) -> some View {
        font(Typeface.font(size, weight))
            .padding(.top, -0.234 * size)
            .padding(.bottom, -0.184 * size)
    }
}
