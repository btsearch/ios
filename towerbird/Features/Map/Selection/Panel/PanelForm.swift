import SwiftUI

extension EnvironmentValues {
    // On glass, rows turn see-through by themselves
    @Entry var hasSolidRows = false
}

struct PanelForm<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        Form {
            content()
                .solidPanelRows()
        }
    }
}

extension View {
    func solidPanelRows() -> some View {
        modifier(SolidPanelRows())
    }
}

private struct SolidPanelRows: ViewModifier {
    @Environment(\.hasSolidRows) private var hasSolidRows

    func body(content: Content) -> some View {
        content
            .listRowBackground(hasSolidRows ? Color(uiColor: .secondarySystemGroupedBackground) : nil)
    }
}
