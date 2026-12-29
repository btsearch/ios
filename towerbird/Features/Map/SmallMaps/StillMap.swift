import SwiftUI

struct StillMap<Overlay: View>: View {
    let frame: (CGSize) -> MapFrame
    @ViewBuilder let overlay: (MapFrame) -> Overlay

    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @State private var shown: Picture?

    var body: some View {
        GeometryReader { proxy in
            let request = MapPictureRequest(basemap: settings.basemap(in: colorScheme), frame: frame(proxy.size))
            let picture = shown ?? Picture(request: request, image: MapPictureCache.shared[request])
            ZStack {
                Color(uiColor: picture.request.basemap.background)
                if let image = picture.image {
                    Image(uiImage: image)
                        .id(picture.request)
                        .transition(.opacity)
                }
                overlay(picture.request.frame)
                    .frame(width: picture.request.frame.size.width, height: picture.request.frame.size.height)
                    .environment(\.colorScheme, picture.request.basemap.isDark ? .dark : .light)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .task(id: request) { await draw(request) }
        }
        .allowsHitTesting(false)
    }

    private struct Picture {
        let request: MapPictureRequest
        let image: UIImage?
    }

    private func draw(_ request: MapPictureRequest) async {
        guard request.frame.size.width > 0, request.frame.size.height > 0 else { return }
        if let shown, shown.request == request, shown.image != nil { return }
        if let image = MapPictureCache.shared[request] {
            shown = Picture(request: request, image: image)
            return
        }
        if shown != nil { try? await Task.sleep(for: InputPause.typing) }
        var retryDelay = Duration.seconds(2)
        while !Task.isCancelled {
            let image = await MapSnapshot.image(of: request.basemap, frame: request.frame)
            if let image { MapPictureCache.shared.store(image, for: request) }
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.25)) { shown = Picture(request: request, image: image) }
            if image != nil { return }
            try? await Task.sleep(for: retryDelay)
            retryDelay = min(retryDelay * 2, .seconds(30))
        }
    }
}

struct StillMapCredits: View {
    var isFaded = false

    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let basemap = settings.basemap(in: colorScheme)
        MapCreditsLine(credit: basemap.credit, isDark: isFaded ? colorScheme == .dark : basemap.isDark, showsLine: false)
            .padding(8)
    }
}

private struct MapPictureRequest: Hashable {
    let basemap: MapBasemap
    let frame: MapFrame
}

@MainActor
private final class MapPictureCache {
    static let shared = MapPictureCache()

    private let images = NSCache<CacheKey<MapPictureRequest>, UIImage>()

    private init() { images.countLimit = 4 }

    subscript(request: MapPictureRequest) -> UIImage? { images.object(forKey: CacheKey(request)) }

    func store(_ image: UIImage, for request: MapPictureRequest) {
        images.setObject(image, forKey: CacheKey(request))
    }
}
