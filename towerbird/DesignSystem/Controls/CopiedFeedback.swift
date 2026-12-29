import SwiftUI

extension View {
    func copiedFeedback(_ copied: Binding<Bool>) -> some View {
        modifier(CopiedFeedback(copied: copied))
    }
}

private struct CopiedFeedback: ViewModifier {
    @Binding var copied: Bool

    private static let shownFor: Duration = .seconds(2)

    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.success, trigger: copied) { _, new in new }
            .task(id: copied) {
                guard copied else { return }
                try? await Task.sleep(for: Self.shownFor)
                guard !Task.isCancelled else { return }
                withAnimation(.snappy) { copied = false }
            }
    }
}
