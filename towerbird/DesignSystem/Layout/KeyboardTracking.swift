import SwiftUI

extension View {
    func tracksKeyboard(_ isVisible: Binding<Bool>, animation: Animation? = .snappy(duration: 0.25)) -> some View {
        onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(animation) { isVisible.wrappedValue = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(animation) { isVisible.wrappedValue = false }
        }
    }
}
