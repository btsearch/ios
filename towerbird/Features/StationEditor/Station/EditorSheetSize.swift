import SwiftUI

extension View {
    func editorSheetSize() -> some View {
        modifier(EditorSheetSize())
    }
}

private struct EditorSheetSize: ViewModifier {
    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        content.presentationSizing(EditorSizing(isWide: app.window.layout == .wide))
    }
}

private struct EditorSizing: PresentationSizing {
    let isWide: Bool

    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        guard isWide else { return AutomaticPresentationSizing.automatic.proposedSize(for: root, context: context) }
        return ProposedViewSize(width: 640, height: 754)
    }
}
