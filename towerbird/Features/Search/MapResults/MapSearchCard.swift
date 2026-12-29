import SwiftUI

struct MapSearchCard: View {
    let tallest: CGFloat

    @Environment(AppModel.self) private var app
    @Environment(\.hasTightRows) private var hasTightRows
    @State private var contentHeight: CGFloat = 0

    // On iOS 26 the search field floats above the keyboard, outside its safe area
    static func fieldRoom(isKeyboardVisible: Bool) -> CGFloat {
        if #available(iOS 26, *) { return isKeyboardVisible ? 72 : 8 }
        return 8
    }

    var body: some View {
        ScrollView {
            MapSearchResults(
                field: app.search,
                results: app.mapSearch,
                onStation: openStation,
                onPoint: { showOnMap(.place($0, framing: .point, marksPoint: true)) },
                onPermit: openPermit,
                onLink: { showOnMap(.place($0.tx.coordinate, framing: .point, select: .links([$0.id]))) },
                onShowOnMap: showMatches
            )
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                withAnimation(.snappy(duration: 0.3)) { contentHeight = height }
            }
        }
        .scrollBounceBehavior(hasTightRows ? .always : .basedOnSize)
        .scrollDismissesKeyboard(hasTightRows ? .immediately : .interactively)
        .frame(height: min(contentHeight, max(tallest, 0)))
        .clipShape(.rect(cornerRadius: 28, style: .continuous))
        .glassBackground(in: .rect(cornerRadius: 28, style: .continuous))
        .opacity(contentHeight > 0 ? 1 : 0)
    }

    private func showOnMap(_ request: MapRequest) {
        app.search.remember()
        app.showOnMap(request)
        guard app.showsSearchOverMap else { return }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func openStation(_ station: Station) {
        guard let location = station.location else { return }
        showOnMap(.place(location.coordinate, framing: .place, select: .location(location.id), station: station.id))
    }

    private func openPermit(_ site: OfficialSite) {
        guard let location = site.location else { return }
        showOnMap(.place(location.coordinate, framing: .place, select: .register(location.id)))
    }

    private func showMatches() {
        showOnMap(.matches(app.search.query))
    }
}
