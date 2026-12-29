import Foundation
@testable import towerbird

extension Catalog {
    @MainActor
    static func signedOut(on server: Server, service: TowerbirdService? = nil) -> Catalog {
        let tokens = TokenStore(server: server)
        let api = APIClient(tokens: tokens, server: server)
        return Catalog(server: server, service: service ?? TowerbirdService(api: api), auth: AuthManager(tokens: tokens, api: api, server: server))
    }
}

// JSON arrays, as the server sends them under `data`
@MainActor
func makeCatalog(_ lookups: [String: String], on known: Server? = nil, service: TowerbirdService? = nil) throws -> Catalog {
    let server = try known ?? Server.parse("catalog-\(UUID().uuidString.lowercased()).test").get()
    let disk = DiskCache(server.storage, .catalog)
    for (name, json) in lookups {
        disk.write(Data(#"{"data":\#(json)}"#.utf8), as: name)
    }
    let catalog = Catalog.signedOut(on: server, service: service)
    try? FileManager.default.removeItem(at: server.storage.folder(.catalog))
    return catalog
}

func decoded<Value: Decodable>(_ type: Value.Type, _ json: String) throws -> Value {
    try JSONDecoder.api.decode(type, from: Data(json.utf8))
}
