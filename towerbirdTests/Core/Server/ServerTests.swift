import Foundation
import Testing
@testable import towerbird

struct ServerTests {
    private static func server(_ address: String) throws -> Server {
        try Server.parse(address).get()
    }

    @Test(arguments: [
        ("btsearch.pl", "btsearch.pl"),
        ("  BTS.Example.org  ", "bts.example.org"),
        ("https://bts.example.org/", "bts.example.org"),
        ("https://bts.example.org:443", "bts.example.org"),
        ("bts.example.org:8443", "bts.example.org:8443"),
        ("localhost", "localhost"),
        ("my-bts.example.org", "my-bts.example.org"),
    ])
    func anAddressBecomesItsHost(_ address: String, _ host: String) throws {
        #expect(try Self.server(address).host == host)
    }

    @Test(arguments: [
        ("", Server.AddressError.empty),
        ("   ", .empty),
        ("http://bts.example.org", .insecure),
        ("ftp://bts.example.org", .insecure),
        ("example", .invalid),
        (".example.org", .invalid),
        ("example.org.", .invalid),
        ("bts_example.org", .invalid),
        ("https://", .invalid),
    ] as [(String, Server.AddressError)])
    func aWrongAddressSaysWhy(_ address: String, _ error: Server.AddressError) {
        guard case let .failure(failure) = Server.parse(address) else {
            Issue.record("\(address) was accepted")
            return
        }
        #expect(failure == error)
    }

    @Test
    func addressesAreBuiltOnTheServer() throws {
        let server = try Self.server("bts.example.org:8443")
        #expect(server.webURL.absoluteString == "https://bts.example.org:8443")
        #expect(server.apiURL.absoluteString == "https://bts.example.org:8443/api/v2")
        #expect(server.apiURL.appending(path: "/stations/7").absoluteString == "https://bts.example.org:8443/api/v2/stations/7")
        #expect(server.web("map?x=1#y").absoluteString == "https://bts.example.org:8443/map?x=1#y")
    }

    @Test
    func uploadsResolveAgainstTheServer() throws {
        let server = try Self.server("bts.example.org")
        #expect(server.uploadURL(nil) == nil)
        #expect(server.uploadURL("") == nil)
        #expect(server.uploadURL("https://cdn.example.net/a.webp")?.absoluteString == "https://cdn.example.net/a.webp")
        #expect(server.uploadURL("/t.webp")?.absoluteString == "https://bts.example.org/t.webp")
        #expect(server.uploadURL("a.jpg")?.absoluteString == "https://bts.example.org/uploads/a.jpg")
        #expect(try Self.server("bts.example.org:8443").uploadURL("a.jpg")?.absoluteString == "https://bts.example.org:8443/uploads/a.jpg")
    }

    @Test
    func aRelativeUploadStartingWithHttpStaysOnTheServer() throws {
        let server = try Self.server("bts.example.org")
        #expect(server.uploadURL("httpdocs/a.jpg")?.absoluteString == "https://bts.example.org/uploads/httpdocs/a.jpg")
        #expect(server.uploadURL("http://cdn.example.net/a.webp")?.absoluteString == "http://cdn.example.net/a.webp")
    }

    @Test
    func signInUsesTheDiscoveredEndpointsAndFallsBackForAMissingOne() throws {
        var server = try Self.server("bts.example.org")
        #expect(!server.canSignIn, "a server without a client ID")
        let defaultRevoke = server.revokeURL

        server.clientID = "app"
        server.auth = Server.AuthEndpoints(
            issuer: "https://bts.example.org/auth",
            authorize: try #require(URL(string: "https://bts.example.org/auth/authorize")),
            token: try #require(URL(string: "https://bts.example.org/auth/custom-token")),
            revoke: nil
        )
        #expect(server.canSignIn)
        #expect(server.oauthClientID == "app")
        #expect(server.tokenURL.absoluteString == "https://bts.example.org/auth/custom-token")
        #expect(server.revokeURL == defaultRevoke)
        #expect(server.oauthIssuer == "https://bts.example.org/auth")
        #expect(Server.official.canSignIn)
    }
}
