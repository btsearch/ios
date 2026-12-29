import SwiftUI

struct ConfirmedSeal: View {
    var body: some View {
        Image(systemName: "checkmark.seal.fill")
            .foregroundStyle(.tint)
            .accessibilityLabel("Confirmed")
    }
}
