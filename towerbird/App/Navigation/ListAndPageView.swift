import SwiftUI

struct ListAndPageView<Root: View, Placeholder: View>: View {
    @Bindable var pages: PageStack
    var hasList = true
    @ViewBuilder let root: () -> Root
    @ViewBuilder let nothingPicked: () -> Placeholder

    @Environment(AppModel.self) private var app

    var body: some View {
        if app.window.layout == .wide, hasList {
            columns(app.window.columns)
        } else {
            PageStackView(pages: pages, root: root)
        }
    }

    private func columns(_ columns: PageColumns) -> some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            root()
                .environment(\.isListColumn, true)
                .toolbar(removing: .sidebarToggle)
                .background { TabBarRoomFix() }
                .navigationSplitViewColumnWidth(columns.list)
        } detail: {
            NavigationStack(path: $pages.pagesOverPicked) {
                Group {
                    if let picked = pages.picked {
                        AppRoutePage(route: picked)
                            .id(picked)
                    } else {
                        nothingPicked()
                    }
                }
                .safeAreaPadding(.leading, columns.fold)
                .navigationDestination(for: AppRoute.self) { route in
                    AppRoutePage(route: route)
                        .safeAreaPadding(.leading, columns.fold)
                }
            }
            .environment(\.pageStates, pages.states)
            // Without a minimum the list covers the page on an upright Duo
            .navigationSplitViewColumnWidth(min: PageColumns.narrowestPage, ideal: PageColumns.narrowestPage)
        }
        .navigationSplitViewStyle(.balanced)
        .ignoresSafeArea()
    }
}

// Until its first resize, a tab counts the tab bar's room twice above a split view
private struct TabBarRoomFix: UIViewRepresentable {
    func makeUIView(context: Context) -> FixingView {
        let view = FixingView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: FixingView, context: Context) {}

    final class FixingView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            let controllers = sequence(first: next) { $0?.next }.lazy.compactMap { $0 as? UIViewController }
            guard let tab = controllers.first(where: { $0.parent is UITabBarController }) else { return }
            tab.view.frame.size.height -= 1
            tab.parent?.view.setNeedsLayout()
        }
    }
}

struct NothingPicked: View {
    let title: LocalizedStringKey
    let systemImage: String
    let hint: LocalizedStringKey

    var body: some View {
        ContentUnavailableView(title, systemImage: systemImage, description: Text(hint))
            .background(Color(uiColor: .systemGroupedBackground))
    }
}
