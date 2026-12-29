import SwiftUI

extension View {
    // On glass, gray text blends with what's behind it and jumps when the sheet turns opaque
    func steadyTextColors() -> some View {
        environment(\.backgroundMaterial, nil)
    }
}
