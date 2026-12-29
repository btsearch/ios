import SwiftUI

struct SheetRetryRow: View {
    let title: LocalizedStringResource
    let retry: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("Try Again", action: retry)
                .font(.subheadline.weight(.semibold))
        }
    }
}
