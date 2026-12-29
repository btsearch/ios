import SwiftUI

extension EnvironmentValues {
    @Entry var isListColumn = false
    @Entry fileprivate var pickedRoute: AppRoute?
}

struct PickList<Content: View>: View {
    let pages: PageStack
    var current: (AppRoute) -> AppRoute = { $0 }
    @ViewBuilder let content: () -> Content

    @Environment(\.isListColumn) private var isListColumn
    @Environment(\.hasSolidRows) private var hasSolidRows

    var body: some View {
        if isListColumn {
            List(selection: Binding(
                get: { pages.picked.map(current) },
                set: { if let picked = $0 { pages.picked = picked } }
            )) {
                content()
                    .listRowSeparator(hasSolidRows ? .automatic : .visible, edges: .bottom)
            }
            .environment(\.pickedRoute, pages.picked.map(current))
        } else {
            List {
                content()
            }
        }
    }
}

struct PickLink<Label: View, Background: View>: View {
    let route: AppRoute
    let idleBackground: Background?
    @ViewBuilder let label: () -> Label

    @Environment(\.isListColumn) private var isListColumn
    @Environment(\.hasSolidRows) private var hasSolidRows
    @Environment(\.pickedRoute) private var picked

    var body: some View {
        if isListColumn {
            NavigationLink(route: route) {
                label()
                    // With a keyboard attached the picked row's text turns white, as if on an accent background
                    .foregroundStyle(Color.primary, Color.secondary, Color(uiColor: .tertiaryLabel))
            }
            .listRowBackground(background)
        } else {
            NavigationLink(route: route, label: label)
        }
    }

    @ViewBuilder
    private var background: some View {
        if picked == route {
            if hasSolidRows {
                Color(uiColor: .systemGray4)
            } else {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(uiColor: .systemFill))
                    .padding(.horizontal, 10)
            }
        } else if let idleBackground {
            idleBackground
        } else if hasSolidRows {
            Color(uiColor: .secondarySystemGroupedBackground)
        }
    }
}

extension PickLink where Background == EmptyView {
    init(route: AppRoute, @ViewBuilder label: @escaping () -> Label) {
        self.init(route: route, idleBackground: nil, label: label)
    }
}
