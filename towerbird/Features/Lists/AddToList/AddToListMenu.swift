import SwiftUI

struct AddToListMenu<Label: View>: View {
    let target: StationTarget
    let label: Label

    @Binding private var isPresented: Bool

    init(target: StationTarget, isPresented: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self.target = target
        _isPresented = isPresented
        self.label = label()
    }

    var body: some View {
        SignInGate(reason: "Sign in to keep stations on your own lists.") {
            isPresented = true
        } label: {
            label
        }
        .sheet(isPresented: $isPresented) {
            AddToListSheet(target: target)
                .presentationDetents([.medium, .large])
        }
    }
}
