import CoreLocation
import SwiftUI

struct FittedSelection: View {
    let presented: PresentedSelection?
    @Binding var contentHeight: CGFloat?

    @Environment(AppModel.self) private var app

    var body: some View {
        MapSelectionContent(presented: presented) { contentHeight = $0 }
            .onChange(of: presented?.selection) { contentHeight = nil }
            .onChange(of: contentHeight, initial: true) { _, height in
                if let height { app.mapStore.selectionSheetDidFit(height, showing: centeredCoordinate) }
            }
    }

    private var centeredCoordinate: CLLocationCoordinate2D? {
        let store = app.mapStore
        guard let selection = presented?.selection else { return nil }
        switch selection {
        case let .plannedEMF(id): return store.plannedEMFSpot(id)?.coordinate
        case let .estimatedSite(id): return store.observed.estimatedSites.site(id)?.coordinate
        case .userLocation: return store.isFollowingUser ? nil : store.controller.userLocation?.coordinate
        case .location, .register, .links: return store.pin(for: selection)?.coordinate
        }
    }
}
