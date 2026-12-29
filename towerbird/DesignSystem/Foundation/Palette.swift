import SwiftUI
import UIKit

enum Palette {
    static let brandTeal: UInt32 = 0x004F6E
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    static func cssHex(_ hex: UInt32) -> String {
        String(format: "#%06x", hex & 0xFFFFFF)
    }

    var cssHex: String {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let channel = { (value: CGFloat) in UInt32((min(max(value, 0), 1) * 255).rounded()) }
        return Self.cssHex(channel(red) << 16 | channel(green) << 8 | channel(blue))
    }
}

extension Color {
    static let brandTeal = Color(uiColor: UIColor(hex: Palette.brandTeal))
    static let changed = Color.dynamic(light: 0x856300, dark: 0xFFD60A)
    static let positive = Color.dynamic(light: 0x006E2F, dark: 0x4AE176)
    static let caution = Color.dynamic(light: 0x904D00, dark: 0xFFB870)
    static let accentText = Color.dynamic(light: 0x0050B3, dark: 0x6CB4FF)

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension OperatorBrand {
    var uiColor: UIColor { UIColor(hex: hex) }
    var color: Color { Color(uiColor: uiColor) }
}
