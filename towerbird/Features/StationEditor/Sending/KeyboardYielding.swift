import SwiftUI

extension View {
    func yieldsToKeyboard() -> some View {
        modifier(KeyboardYielding())
    }
}

private struct KeyboardYielding: ViewModifier {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var isKeyboardVisible = false

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            if !isKeyboardVisible || verticalSizeClass != .compact {
                content
            }
        }
        .tracksKeyboard($isKeyboardVisible, animation: nil)
    }
}
