import SwiftUI

struct TabPlaceholder<Actions: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
            actions()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

extension TabPlaceholder where Actions == EmptyView {
    init(title: LocalizedStringKey, systemImage: String) {
        self.init(title: title, systemImage: systemImage) { EmptyView() }
    }
}
