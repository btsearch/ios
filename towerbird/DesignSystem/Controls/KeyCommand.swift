import SwiftUI

extension View {
    func keyCommand(_ title: LocalizedStringKey, _ shortcut: KeyboardShortcut, isEnabled: Bool = true, action: @escaping () -> Void) -> some View {
        background {
            Button(title, action: action)
                .keyboardShortcut(shortcut)
                .disabled(!isEnabled)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }
}
