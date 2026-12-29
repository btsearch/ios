import SwiftUI

struct AppMark: View {
    let size: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
        Image(.appMark)
            .resizable()
            .scaledToFit()
            .foregroundStyle(colorScheme == .dark ? Color.white : Color.black)
            .frame(width: size, height: size)
            .background(colorScheme == .dark ? Color.black : Color.white, in: shape)
            .overlay { shape.strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}
