import SwiftUI

extension View {
    // On an iPad a dialog points at the middle of the page, so a wide window gets an alert
    func pageConfirmation<Value, Actions: View, Message: View>(
        _ title: Text,
        presenting value: Binding<Value?>,
        @ViewBuilder actions: @escaping (Value) -> Actions,
        @ViewBuilder message: @escaping (Value) -> Message
    ) -> some View {
        modifier(PageConfirmation(title: title, value: value, actions: actions, message: message))
    }
}

private struct PageConfirmation<Value, Actions: View, Message: View>: ViewModifier {
    let title: Text
    @Binding var value: Value?
    let actions: (Value) -> Actions
    let message: (Value) -> Message

    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        let isWide = app.window.layout == .wide
        let isPresented = Binding(isPresent: $value)
        content
            .confirmationDialog(title, isPresented: isWide ? .constant(false) : isPresented, titleVisibility: .visible, presenting: value, actions: actions, message: message)
            .alert(title, isPresented: isWide ? isPresented : .constant(false), presenting: value) { value in
                actions(value)
                Button("Cancel", role: .cancel) {}
            } message: { value in
                message(value)
            }
    }
}
