import SwiftUI

extension View {
    func errorAlert(_ message: Binding<String?>, title: LocalizedStringKey = "Something Went Wrong") -> some View {
        alert(title, isPresented: Binding(isPresent: message)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
