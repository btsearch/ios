import Foundation

struct ServerStorage: Sendable {
    enum Setting: String, CaseIterable {
        case recentSearches = "search:recent:map"
        case submissionFilters = "submissions.filters"
        case dismissedAnnouncement = "announcement.dismissed"
        case mapRegion = "map.region"
        case accountID = "auth.account"
        case stationsSort = "stations.sort"
        case trailsNetwork = "map.trails.network"
        case coverage = "map.coverage"
        case refusedObservationScopes = "auth.observation-scopes.refused"
        case refusedReportingScopes = "auth.reporting-scopes.refused"
    }

    enum Cache: String, CaseIterable {
        case catalog
        // Raw value is the cache folder name
        case microwaveLinks = "radiolines"
    }

    static let keptFormsQueue = DispatchQueue(label: "KeptForms", qos: .userInitiated)

    static var keptFormsRoot: URL {
        URL.applicationSupportDirectory.appending(path: "edit-forms", directoryHint: .isDirectory)
    }

    static var keptFormAccountFolders: [URL] {
        subfolders(of: keptFormsRoot).flatMap(subfolders)
    }

    let server: Server

    func key(_ setting: Setting) -> String {
        name(setting.rawValue)
    }

    var tokensAccount: String { name("oauth.tokens") }

    func folder(_ cache: Cache) -> URL {
        cachesRoot.appending(path: cache.rawValue, directoryHint: .isDirectory)
    }

    func keptFormsFolder(account: String) -> URL {
        keptFormsServerFolder.appending(path: Data(account.utf8).sha256Hex, directoryHint: .isDirectory)
    }

    func erase() {
        for setting in Setting.allCases {
            UserDefaults.standard.removeObject(forKey: key(setting))
        }
        Keychain.delete(tokensAccount)
        try? FileManager.default.removeItem(at: cachesRoot)
        Self.removeKeptForms(at: keptFormsServerFolder)
    }

    func erase(account: String) {
        Self.removeKeptForms(at: keptFormsFolder(account: account))
    }

    private static func removeKeptForms(at folder: URL) {
        keptFormsQueue.sync { try? FileManager.default.removeItem(at: folder) }
    }

    private static func subfolders(of folder: URL) -> [URL] {
        let entries = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        return entries.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
    }

    // btsearch.pl has no suffix, so old sign-ins and settings survive an update
    private func name(_ base: String) -> String {
        server.isOfficial ? base : base + "." + server.host.replacingOccurrences(of: ":", with: "_")
    }

    private var cachesRoot: URL {
        URL.cachesDirectory.appending(path: name("catalog"), directoryHint: .isDirectory)
    }

    private var keptFormsServerFolder: URL {
        Self.keptFormsRoot.appending(path: name("forms"), directoryHint: .isDirectory)
    }
}

extension Server {
    var storage: ServerStorage { ServerStorage(server: self) }
}
