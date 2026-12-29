import Foundation
import Testing
@testable import towerbird

struct UploadLinkTests {
    private struct Holder: Decodable {
        let image: UploadLink
    }

    private static func decode(_ path: String, with decoder: JSONDecoder) throws -> UploadLink {
        try decoder.decode(Holder.self, from: Data(#"{"image":"\#(path)"}"#.utf8)).image
    }

    @Test
    func aPathIsResolvedAgainstTheServerThatSentIt() throws {
        let server = try Server.parse("bts.example.org:8443").get()
        let decoder = JSONDecoder.api(for: server)
        #expect(try Self.decode("a.jpg", with: decoder).url?.absoluteString == "https://bts.example.org:8443/uploads/a.jpg")
        #expect(try Self.decode("/t.webp", with: decoder).url?.absoluteString == "https://bts.example.org:8443/t.webp")
        #expect(try Self.decode("https://cdn.example.net/a.webp", with: decoder).url?.absoluteString == "https://cdn.example.net/a.webp")
    }

    @Test
    func aDecoderWithoutAServerKeepsOnlyThePath() throws {
        let link = try Self.decode("a.jpg", with: .api)
        #expect(link.path == "a.jpg")
        #expect(link.url == nil)
    }

    @Test
    func photosAndAvatarsUseTheResolvedAddress() throws {
        let decoder = JSONDecoder.api(for: .official)
        let photo = try decoder.decode(Photo.self, from: Data(#"{"id":"p","urls":{"thumb":"t.webp","display":"d.webp"}}"#.utf8))
        #expect(photo.thumbURL?.absoluteString == "https://btsearch.pl/uploads/t.webp")
        #expect(photo.fullURL == nil)
        let user = try decoder.decode(UserRef.self, from: Data(#"{"id":"u","image":"/avatars/u.png"}"#.utf8))
        #expect(user.avatarURL?.absoluteString == "https://btsearch.pl/avatars/u.png")
    }
}
