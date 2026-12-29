import SwiftUI

struct MicrowaveLinkMark: View {
    let group: MicrowaveLinkGroup
    var size: CGFloat = 32

    var body: some View {
        if let brand = group.brand {
            OperatorBadge(brand: brand, size: size)
        } else {
            Circle()
                .fill(Color(uiColor: group.color))
                .frame(width: size * 0.5, height: size * 0.5)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}
