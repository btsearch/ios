import SwiftUI

struct SheetLoadFailure: View {
    var title: LocalizedStringKey?
    let message: String?
    let retry: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(.headline)
            }
            if let message {
                Text(message)
                    .foregroundStyle(.secondary)
                Button("Try Again") { Task { await retry() } }
                    .glassButtonStyle()
            }
        }
    }
}
