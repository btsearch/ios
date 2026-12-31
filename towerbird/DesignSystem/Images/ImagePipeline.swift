import SwiftDraw
import SwiftUI
import Synchronization

// `NSCache` is thread-safe
final class ImageMemoryCache: @unchecked Sendable {
    private let cache = NSCache<NSString, UIImage>()

    init(totalCostLimit: Int) {
        cache.totalCostLimit = totalCostLimit
    }

    func image(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func insert(_ image: UIImage, forKey key: String, cost: Int) {
        cache.setObject(image, forKey: key as NSString, cost: cost)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

actor ImagePipeline {
    enum Request: Hashable, Sendable {
        case photo(URL, maxPixelSize: CGFloat)
        // SwiftDraw's default scale hops to the main thread, so it has to be passed
        case logo(URL, fitting: CGSize, scale: CGFloat)

        fileprivate var key: String {
            switch self {
            case let .photo(url, maxPixelSize): "\(url.absoluteString)|\(Int(maxPixelSize))"
            case let .logo(url, size, scale): "\(url.absoluteString)|\(Int(size.width))x\(Int(size.height))@\(scale)"
            }
        }
    }

    static let shared = ImagePipeline(tokens: nil)

    private static let logoFailureMemory: TimeInterval = 10 * 60

    private static let cache = ImageMemoryCache(totalCostLimit: 64 * 1024 * 1024)

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.httpAdditionalHeaders = ["User-Agent": APIClient.userAgent]
        configuration.urlCache = URLCache(memoryCapacity: 16 * 1024 * 1024, diskCapacity: 256 * 1024 * 1024)
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: configuration)
    }()

    private let tokens: TokenStore?
    private var inFlight: [String: Task<UIImage?, Never>] = [:]
    private var logos: [URL: SVG] = [:]
    private var logoDownloads: [URL: Task<Void, Never>] = [:]
    private var logoFailures: [URL: Date] = [:]
    private var sessionGeneration = 0
    private nonisolated let logoShapes = Mutex<[URL: LogoShape]>([:])

    init(tokens: TokenStore?) {
        self.tokens = tokens
        tokens?.onSessionEnd { [weak self] in await self?.forgetSignedInImages() }
    }

    nonisolated func cachedImage(for request: Request) -> UIImage? {
        Self.cache.image(forKey: request.key)
    }

    nonisolated func logoShape(_ url: URL) -> LogoShape? {
        logoShapes.withLock { $0[url] }
    }

    func removeAll() {
        Self.cache.removeAll()
        logos.removeAll()
        logoFailures.removeAll()
    }

    private func forgetSignedInImages() {
        sessionGeneration += 1
        inFlight.removeAll()
        logoDownloads.removeAll()
        logoShapes.withLock { $0.removeAll() }
        removeAll()
        Self.session.configuration.urlCache?.removeAllCachedResponses()
    }

    func image(for request: Request) async -> UIImage? {
        let key = request.key
        if let cached = Self.cache.image(forKey: key) { return cached }
        let generation = sessionGeneration
        if let running = inFlight[key] {
            let image = await running.value
            guard generation == sessionGeneration else { return await self.image(for: request) }
            return image
        }

        let task = Task<UIImage?, Never> {
            switch request {
            case let .photo(url, maxPixelSize): return await photo(url, maxPixelSize: maxPixelSize)
            case let .logo(url, size, scale): return await logo(url, fitting: size, scale: scale)
            }
        }
        inFlight[key] = task
        let image = await task.value
        // A request still running when the session ends finishes with the old token
        guard generation == sessionGeneration else { return await self.image(for: request) }
        inFlight[key] = nil
        if let image {
            Self.cache.insert(image, forKey: key, cost: Int(image.size.width * image.size.height * image.scale * image.scale * 4))
        }
        return image
    }

    private func photo(_ url: URL, maxPixelSize: CGFloat) async -> UIImage? {
        let authorization = await authorization(for: url)
        return await Task.detached(priority: .userInitiated) {
            if url.isFileURL {
                return (try? Data(contentsOf: url)).flatMap { CGImage.thumbnail(of: $0, maxPixelSize: maxPixelSize) }.map(UIImage.init(cgImage:))
            }
            guard let (data, _) = try? await Self.session.data(for: Self.request(url, authorization: authorization)) else { return nil }
            return CGImage.thumbnail(of: data, maxPixelSize: maxPixelSize).map(UIImage.init(cgImage:))
        }.value
    }

    private func logo(_ url: URL, fitting size: CGSize, scale: CGFloat) async -> UIImage? {
        guard let svg = await logoDocument(url), svg.size.width > 0, svg.size.height > 0 else { return nil }
        let factor = min(size.width / svg.size.width, size.height / svg.size.height)
        return svg.scaled(factor).rasterize(scale: max(scale, 1))
    }

    private func logoDocument(_ url: URL) async -> SVG? {
        if let svg = logos[url] { return svg }
        if let failedAt = logoFailures[url], Date.now.timeIntervalSince(failedAt) < Self.logoFailureMemory { return nil }
        let download = logoDownloads[url] ?? startLogoDownload(url)
        await download.value
        return logos[url]
    }

    private func startLogoDownload(_ url: URL) -> Task<Void, Never> {
        let generation = sessionGeneration
        let task = Task<Void, Never> {
            defer { if generation == sessionGeneration { logoDownloads[url] = nil } }
            let request = Self.request(url, authorization: await authorization(for: url))
            guard let (data, response) = try? await Self.session.data(for: request), generation == sessionGeneration else { return }
            let status = (response as? HTTPURLResponse)?.statusCode
            guard status == 200, let svg = SVG(data: data) else {
                if status != 401, status != 403 { logoFailures[url] = .now }
                return
            }
            logoFailures[url] = nil
            let shape = LogoShape(svg)
            logoShapes.withLock { $0[url] = shape }
            logos[url] = svg
        }
        logoDownloads[url] = task
        return task
    }

    private func authorization(for url: URL) async -> String? {
        await tokens?.authorization(for: url)
    }

    private static func request(_ url: URL, authorization: String?) -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)
        request.setValue(authorization, forHTTPHeaderField: "Authorization")
        return request
    }
}

extension EnvironmentValues {
    @Entry var imagePipeline: ImagePipeline = .shared
}
