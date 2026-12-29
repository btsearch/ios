import SwiftUI

struct RemoteImage: View {
    let url: URL?
    let pointSize: CGFloat
    var contentMode: ContentMode = .fill

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        PipelineImage(request: url.map { .photo($0, maxPixelSize: pointSize * displayScale) }, animation: .easeOut(duration: 0.2)) { phase in
            ZStack {
                if contentMode == .fill {
                    Color(uiColor: .tertiarySystemFill)
                }
                if case let .loaded(image) = phase {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .transition(.opacity)
                } else {
                    Image(systemName: "photo")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                }
            }
            .clipped()
        }
    }
}
