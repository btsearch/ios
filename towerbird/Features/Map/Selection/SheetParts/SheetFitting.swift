import SwiftUI

extension View {
    func fitsSheet(_ height: CGFloat?, fitHeight: @escaping (CGFloat) -> Void) -> some View {
        onChange(of: height.map { $0.rounded(.up) }) { _, height in
            if let height { fitHeight(height) }
        }
    }
}
