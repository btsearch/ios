import SwiftUI

extension View {
    // The editor's sheet can't push My Submissions, so it opens once the sheet is gone
    func editorSheet<Item: Identifiable, Editor: View>(item: Binding<Item?>, @ViewBuilder editor: @escaping (_ item: Item, _ showSubmissions: @escaping () -> Void) -> Editor) -> some View {
        modifier(EditorSheet(item: item, editor: editor))
    }
}

private struct EditorSheet<Item: Identifiable, Editor: View>: ViewModifier {
    @Binding var item: Item?
    let editor: (Item, @escaping () -> Void) -> Editor

    @Environment(AppModel.self) private var app
    @State private var opensSubmissions = false

    func body(content: Content) -> some View {
        content
            .sheet(item: $item, onDismiss: showSubmissionsIfAsked) { item in
                editor(item) { opensSubmissions = true }
            }
    }

    private func showSubmissionsIfAsked() {
        guard opensSubmissions else { return }
        opensSubmissions = false
        app.showMySubmissions()
    }
}
