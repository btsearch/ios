import SwiftUI

enum AvatarPlaceholder {
    static let color = Color.brandTeal

    static func initial(of name: String) -> String {
        String(name.prefix(1)).uppercased()
    }
}

struct AvatarView: View {
    let url: URL?
    let name: String
    let size: CGFloat

    var body: some View {
        Group {
            if let url {
                RemoteImage(url: url, pointSize: size)
            } else {
                AvatarPlaceholder.color
                    .overlay {
                        Text(AvatarPlaceholder.initial(of: name))
                            .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }
}
