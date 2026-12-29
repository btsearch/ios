import SwiftUI

struct RoleBadge: View {
    let role: String?

    var body: some View {
        if let style = RoleStyle(role) {
            HStack(spacing: 4) {
                Image(systemName: style.symbol)
                    .accessibilityHidden(true)
                Text(style.title)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(style.label)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(style.tint.opacity(0.12), in: .capsule)
            .accessibilityElement(children: .combine)
        }
    }
}
