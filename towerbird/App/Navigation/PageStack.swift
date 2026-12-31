import Observation
import SwiftUI

@MainActor
@Observable
final class PageStack {
    var path: [AppRoute] = [] {
        didSet { if path != oldValue { states.keep(for: path) } }
    }

    @ObservationIgnored let states = PageStates()

    private var pickedIndex: Int? {
        path.firstIndex { !$0.isInListColumn }
    }

    var picked: AppRoute? {
        get { pickedIndex.map { path[$0] } }
        set { path = newValue.map { $0.pagesInListColumn + [$0] } ?? path.filter(\.isInListColumn) }
    }

    var pagesOverPicked: [AppRoute] {
        get { pickedIndex.map { Array(path[($0 + 1)...]) } ?? [] }
        set {
            guard let pickedIndex else { return }
            path = path[...pickedIndex] + newValue
        }
    }
}

@MainActor
final class PageStates {
    private var states: [AppRoute: [AnyObject]] = [:]
    private var path: [AppRoute] = []

    func state<Value: AnyObject>(for route: AppRoute, make: () -> Value) -> Value {
        let shown = path.count { $0 == route }
        guard shown > 0 else { return make() }
        let kept = states[route] ?? []
        if kept.count >= shown, let value = kept.last as? Value { return value }
        let value = make()
        states[route] = kept + [value]
        return value
    }

    fileprivate func keep(for path: [AppRoute]) {
        self.path = path
        for (route, kept) in states {
            let shown = path.count { $0 == route }
            states[route] = shown == 0 ? nil : Array(kept.prefix(shown))
        }
    }
}

extension EnvironmentValues {
    @Entry var pageStates: PageStates?
}

@MainActor
final class PageStateHolder<Value: AnyObject> {
    private var value: Value?

    func value(for route: AppRoute, in states: PageStates?, make: () -> Value) -> Value {
        if let value { return value }
        let value = states?.state(for: route, make: make) ?? make()
        self.value = value
        return value
    }
}

struct PageStackView<Root: View>: View {
    @Bindable var pages: PageStack
    @ViewBuilder let root: () -> Root

    @Environment(AppModel.self) private var app

    // Before iOS 26 only the stack can color the back button
    private var hasWhiteBackButton: Bool {
        if #available(iOS 26, *) { return false }
        return pages.path.last == .settings(.about) && app.window.hasBarsOnTop
    }

    private var pageTint: Color? { hasWhiteBackButton ? .accentColor : nil }

    var body: some View {
        NavigationStack(path: $pages.path) {
            root()
                .sidePanelPage()
                .tint(pageTint)
                .navigationDestination(for: AppRoute.self) { AppRoutePage(route: $0).sidePanelPage().tint(pageTint) }
        }
        .tint(hasWhiteBackButton ? .white : nil)
        .environment(\.pageStates, pages.states)
    }
}
