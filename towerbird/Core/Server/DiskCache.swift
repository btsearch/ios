import Foundation

struct DiskCache: Sendable {
    private let directory: URL

    init(_ storage: ServerStorage, _ cache: ServerStorage.Cache) {
        directory = storage.folder(cache)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func read(_ name: String) -> Data? {
        try? Data(contentsOf: fileURL(name))
    }

    func write(_ data: Data?, as name: String) {
        guard let data else { return }
        try? data.write(to: fileURL(name), options: .atomic)
    }

    func isStale(_ name: String, maxAge: TimeInterval) -> Bool {
        let url = fileURL(name)
        guard let date = (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)))?[.modificationDate] as? Date else { return true }
        return Date().timeIntervalSince(date) > maxAge
    }

    private func fileURL(_ name: String) -> URL {
        directory.appending(path: "\(name).json")
    }
}
