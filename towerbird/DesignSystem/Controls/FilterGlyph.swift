import SwiftUI

struct FilterGlyph: View {
    let activeCount: Int

    var body: some View {
        Image(systemName: activeCount > 0 ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            .foregroundStyle(activeCount > 0 ? Color.accentColor : Color.primary)
            .contentTransition(.symbolEffect(.replace))
    }
}
