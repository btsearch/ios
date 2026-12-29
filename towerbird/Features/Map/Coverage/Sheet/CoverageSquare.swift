import SwiftUI

struct CoverageSquare: View {
    let colorIndex: Int?
    let side: CGFloat
    let isDark: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(Color(uiColor: UIColor(hex: CoveragePalette.direction(colorIndex, isDark: isDark))))
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}
