import SwiftUI

struct MainPhotoMark: View {
    enum Size {
        case thumbnail, tile
    }

    let isMain: Bool
    let size: Size

    var body: some View {
        Image(systemName: isMain ? "star.fill" : "star")
            .font(size == .tile ? .caption.weight(.semibold) : .caption2.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: size == .tile ? 26 : 20, height: size == .tile ? 26 : 20)
            .background(Color.black.opacity(isMain ? 0.6 : 0.36), in: .circle)
            .padding(size == .tile ? 6 : 4)
    }
}
