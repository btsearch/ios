import SwiftUI

enum ImagePhase {
    case loading, loaded(UIImage), failed
}

struct PipelineImage<Content: View>: View {
    let request: ImagePipeline.Request?
    let animation: Animation
    @ViewBuilder let content: (ImagePhase) -> Content

    @Environment(\.imagePipeline) private var pipeline
    @State private var loaded: (request: ImagePipeline.Request, image: UIImage?)?

    var body: some View {
        content(phase)
            .task(id: request) {
                guard let request else { return }
                if let cached = pipeline.cachedImage(for: request) {
                    loaded = (request, cached)
                    return
                }
                let image = await pipeline.image(for: request)
                guard !Task.isCancelled else { return }
                withAnimation(animation) { loaded = (request, image) }
            }
    }

    private var phase: ImagePhase {
        guard let request else { return .failed }
        if let cached = pipeline.cachedImage(for: request) { return .loaded(cached) }
        guard let loaded, loaded.request == request else { return .loading }
        return loaded.image.map(ImagePhase.loaded) ?? .failed
    }
}
