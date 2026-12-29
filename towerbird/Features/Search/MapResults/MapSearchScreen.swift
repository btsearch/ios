import SwiftUI

struct MapSearchScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @State private var snapshot: UIView?
    @State private var isKeyboardVisible = false

    var body: some View {
        let bottomInset = MapSearchCard.fieldRoom(isKeyboardVisible: isKeyboardVisible)

        GeometryReader { proxy in
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                MapSearchCard(tallest: proxy.size.height - bottomInset - 12)
                    .padding(.horizontal, 12)
                    .padding(.bottom, bottomInset)
            }
        }
        .background {
            backdrop
                .ignoresSafeArea()
        }
        .onAppear {
            snapshot = app.mapStore.controller.backdrop
            app.mapSearch.searchAgainIfSourceChanged()
        }
        .tracksKeyboard($isKeyboardVisible)
    }

    // A picture taken before the window turned would have the wrong shape
    @ViewBuilder
    private var backdrop: some View {
        if app.keepsLiveMapInSearch {
            StationMapView(store: app.mapStore, basemap: settings.basemap(in: colorScheme), userAvatar: nil, showsUserLocation: app.location.isGranted)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            MapSnapshotBackdrop(snapshot: snapshot)
        }
    }
}
