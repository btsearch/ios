import SwiftUI

struct AppMark: View {
    let size: CGFloat

    var body: some View {
        Image(.appMark)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.225, style: .continuous))
            .accessibilityHidden(true)
    }
}
