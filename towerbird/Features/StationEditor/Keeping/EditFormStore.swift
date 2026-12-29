import Foundation

struct FormKey: Hashable, Sendable {
    let url: URL

    init(server: Server, account: String, form: String) {
        url = server.storage.keptFormsFolder(account: account).appending(path: Data(form.utf8).sha256Hex + ".json")
    }
}

enum EditFormStore {
    static let maxAge: TimeInterval = 14 * 24 * 3600

    private static var queue: DispatchQueue { ServerStorage.keptFormsQueue }

    static func read(_ key: FormKey, done: @escaping @Sendable (Data?) -> Void) {
        queue.async { done(readNow(key)) }
    }

    static func write(_ key: FormKey, _ data: Data, done: @escaping @Sendable (Bool) -> Void) {
        queue.async { done(writeNow(key, data)) }
    }

    static func writeImmediately(_ key: FormKey, _ data: Data) -> Bool {
        queue.sync { writeNow(key, data) }
    }

    static func delete(_ key: FormKey) {
        queue.async { try? FileManager.default.removeItem(at: key.url) }
    }

    static func deleteImmediately(_ key: FormKey) {
        queue.sync { try? FileManager.default.removeItem(at: key.url) }
    }

    static func sweep() {
        let startedAt = Date.now
        queue.async { sweep(ServerStorage.keptFormAccountFolders, photos: SubmissionPhotoFiles.folder, startedAt: startedAt) }
    }

    private static func readNow(_ key: FormKey) -> Data? {
        let file = key.url
        guard let date = modified(file) else { return nil }
        guard Date.now.timeIntervalSince(date) < maxAge, let data = try? Data(contentsOf: file) else {
            try? FileManager.default.removeItem(at: file)
            return nil
        }
        return data
    }

    private static func writeNow(_ key: FormKey, _ data: Data) -> Bool {
        let file = key.url
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            ServerStorage.keptFormsRoot.excludeFromBackup()
            try data.write(to: file, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    static func sweep(_ accountFolders: [URL], photos: URL, startedAt: Date) {
        let manager = FileManager.default
        var named = Set<String>()
        for folder in accountFolders {
            for file in (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
                guard let date = modified(file), startedAt.timeIntervalSince(date) < maxAge,
                      let data = try? Data(contentsOf: file),
                      let form = KeptForm.decode(data) else {
                    try? manager.removeItem(at: file)
                    continue
                }
                named.formUnion(form.photoFiles)
            }
        }
        SubmissionPhotoFiles.removeUnnamed(in: photos, keeping: named, createdBefore: startedAt)
    }

    private static func modified(_ url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }
}
