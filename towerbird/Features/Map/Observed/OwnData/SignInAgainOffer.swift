import SwiftUI

struct SignInAgainOffer: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sign in again to see your own measurements.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SignInButton("Sign In Again")
                .buttonStyle(.bordered)
                .font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
