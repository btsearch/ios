import SwiftUI

struct StationPhotosTab: View {
    let photos: LoadState<[Photo]>
    let stationID: Int
    @Binding var openedPhoto: Int?
    let retry: () -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        Group {
            switch photos {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
            case .failed:
                TabPlaceholder(title: "Couldn't Load Photos", systemImage: "exclamationmark.triangle") {
                    Button("Try Again", action: retry)
                        .glassButtonStyle()
                }
            case let .loaded(list) where list.isEmpty:
                TabPlaceholder(title: "No Photos Yet", systemImage: "photo.on.rectangle")
            case let .loaded(list):
                PhotoGrid(photos: list) { openedPhoto = $0 }
                    .padding(.horizontal, 16)
            }
        }
        .photoViewer(index: $openedPhoto) {
            (photos.value ?? []).map { photo in
                PhotoViewer.Item(photo: photo, context: .station(stationID), operatorName: { app.catalog.operatorName($0) })
            }
        }
    }
}
