import Foundation
import Testing
@testable import towerbird

struct ServerProbeTests {
    @Test(arguments: [
        ("https://bts.example.org/oauth/token", true),
        ("https://auth.bts.example.org/token", true),
        ("https://BTS.Example.org/token", true),
        ("http://bts.example.org/token", false),
        ("https://evilbts.example.org/token", false),
        ("https://bts.example.org.evil.net/token", false),
        ("https://elsewhere.net/token", false),
        ("https://example.org/token", true),
        ("https://org/token", false),
        ("https://other.example.org/token", false),
    ])
    func signInStaysOnTheServersHttpsDomain(_ address: String, _ belongs: Bool) throws {
        let server = try Server.parse("bts.example.org").get()
        let url = try #require(URL(string: address))
        #expect(ServerProbe.belongs(url, to: server) == belongs)
    }
}
