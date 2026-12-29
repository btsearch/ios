import SwiftUI

struct ResetFiltersSection: View {
    let action: () -> Void

    var body: some View {
        Section {
            Button("Reset Filters", systemImage: "arrow.counterclockwise", role: .destructive, action: action)
                .menuActionDismissBehavior(.enabled)
        }
    }
}

extension LocalizedStringKey {
    static func filters(activeCount: Int) -> LocalizedStringKey {
        activeCount > 0 ? "Filters, \(activeCount) on" : "Filters"
    }
}
