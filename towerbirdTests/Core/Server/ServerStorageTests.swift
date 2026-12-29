import Foundation
import Testing
@testable import towerbird

@Suite(.serialized)
struct ServerStorageTests {
    private static func server(_ address: String) throws -> Server {
        try Server.parse(address).get()
    }

    private static func keepForm(_ storage: ServerStorage, account: String) throws -> URL {
        let folder = storage.keptFormsFolder(account: account)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "form.json")
        try Data("{}".utf8).write(to: file)
        return file
    }

    private static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    @Test
    func forgettingAServerErasesItsSettingsCachesAndKeptForms() throws {
        let server = try Self.server("forget.example.org")
        let other = try Self.server("keep.example.org")
        UserDefaults.standard.set("x", forKey: server.storage.key(.recentSearches))
        UserDefaults.standard.set("y", forKey: other.storage.key(.recentSearches))
        DiskCache(server.storage, .microwaveLinks).write(Data("[]".utf8), as: "licensees")
        let form = try Self.keepForm(server.storage, account: "user-1")
        let otherForm = try Self.keepForm(other.storage, account: "user-1")
        defer {
            UserDefaults.standard.removeObject(forKey: other.storage.key(.recentSearches))
            other.storage.erase()
        }

        server.storage.erase()

        #expect(UserDefaults.standard.string(forKey: server.storage.key(.recentSearches)) == nil)
        #expect(UserDefaults.standard.string(forKey: other.storage.key(.recentSearches)) == "y")
        #expect(!Self.exists(server.storage.folder(.microwaveLinks)))
        #expect(!Self.exists(form))
        #expect(Self.exists(otherForm))
    }

    @Test
    func signingOutErasesOnlyThatAccountsKeptForms() throws {
        let server = try Self.server("account.example.org")
        UserDefaults.standard.set("kept", forKey: server.storage.key(.stationsSort))
        let signedOut = try Self.keepForm(server.storage, account: "user-1")
        let other = try Self.keepForm(server.storage, account: "user-2")
        defer { server.storage.erase() }

        server.storage.erase(account: "user-1")

        #expect(UserDefaults.standard.string(forKey: server.storage.key(.stationsSort)) == "kept")
        #expect(!Self.exists(signedOut))
        #expect(Self.exists(other))
    }

    @Test
    func aFormWriteQueuedBeforeSigningOutDoesNotBringTheFolderBack() throws {
        let server = try Self.server("queued.example.org")
        defer { server.storage.erase() }
        let gate = DispatchSemaphore(value: 0)
        ServerStorage.keptFormsQueue.async { gate.wait() }
        EditFormStore.write(FormKey(server: server, account: "user-1", form: "station-1"), Data("{}".utf8)) { _ in }
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.1) { gate.signal() }

        server.storage.erase(account: "user-1")
        ServerStorage.keptFormsQueue.sync {}

        #expect(!Self.exists(server.storage.keptFormsFolder(account: "user-1")))
    }

    @Test
    func btsearchKeepsItsStorageNamesAndOtherServersGetTheirOwn() throws {
        let other = try Self.server("bts.example.org:8443")
        #expect(Server.official.isOfficial)
        #expect(!other.isOfficial)
        #expect(Server.official.storage.keptFormsFolder(account: "a").deletingLastPathComponent().lastPathComponent == "forms")
        #expect(other.storage.keptFormsFolder(account: "a").deletingLastPathComponent().lastPathComponent == "forms.bts.example.org_8443")
        #expect(Server.official.storage.key(.mapRegion) == "map.region")
        #expect(other.storage.key(.mapRegion) == "map.region.bts.example.org_8443")
    }

    @Test
    func aServersTokenStaysWithThatServer() throws {
        let other = try Self.server("bts.example.org")
        #expect(Server.official.storage.tokensAccount == "oauth.tokens")
        #expect(other.storage.tokensAccount == "oauth.tokens.bts.example.org")
        #expect(Server.official.storage.folder(.catalog) != other.storage.folder(.catalog))
    }
}
