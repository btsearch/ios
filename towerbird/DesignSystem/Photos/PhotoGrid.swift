import SwiftUI

struct PhotoGrid: View {
    let photos: [Photo]
    let open: (Int) -> Void

    private let columns = [GridItem(.flexible(), spacing: 2), GridItem(.flexible(), spacing: 2), GridItem(.flexible(), spacing: 2)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 2) {
            ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                Button { open(index) } label: {
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { RemoteImage(url: photo.thumbURL, pointSize: 130) }
                        .clipped()
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(photo.note ?? String(localized: "Photo \(index + 1)"))
            }
        }
        .clipShape(.card)
    }
}
