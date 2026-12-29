import SwiftUI

enum RoleStyle {
    case admin, editor

    init?(_ role: String?) {
        switch role {
        case "admin": self = .admin
        case "editor": self = .editor
        default: return nil
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .admin: "Administrator"
        case .editor: "Editor"
        }
    }

    var symbol: String {
        switch self {
        case .admin: "crown.fill"
        case .editor: "checkmark.shield.fill"
        }
    }

    var tint: Color {
        switch self {
        case .admin: Self.adminTint
        case .editor: Self.editorTint
        }
    }

    var label: Color {
        switch self {
        case .admin: Self.adminLabel
        case .editor: Self.editorTint
        }
    }

    private static let adminTint = Color(uiColor: UIColor(hex: 0xFF2056))
    private static let adminLabel = Color.dynamic(light: 0xC70036, dark: 0xFF637E)
    private static let editorTint = Color.dynamic(light: Palette.brandTeal, dark: 0x449AC0)
}
