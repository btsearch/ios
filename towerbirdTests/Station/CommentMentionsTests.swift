import Foundation
import Testing
@testable import towerbird

struct CommentMentionsTests {
    private static func links(in content: String, mentions: String) throws -> [String] {
        let quoted = String(decoding: try JSONEncoder().encode(content), as: UTF8.self)
        let json = #"{"id":"c","content":\#(quoted),"createdAt":"2026-03-01T10:00:00Z","mentions":[\#(mentions)]}"#
        let text = try JSONDecoder.api.decode(Comment.self, from: Data(json.utf8)).linkedContent
        return text.runs.compactMap { run in
            run.link.flatMap(MentionLink.username).map { "\(String(text[run.range].characters))>\($0)" }
        }
    }

    private static let jan = #"{"username":"jan","user":{"id":"u1","username":"janek","name":null,"image":null}}"#

    @Test(arguments: [
        ("Thanks @Jan!", ["@Jan>janek"]),
        ("@jan. See you", ["@jan>janek"]),
        ("Żółć 📡 (@jan)\n@jan_-", ["@jan>janek", "@jan>janek"]),
        ("jan@jan.pl https://x.pl/@jan @@jan @janusz", [])
    ] as [(String, [String])])
    func onlyWholeListedNamesBecomeLinks(content: String, expected: [String]) throws {
        #expect(try Self.links(in: content, mentions: Self.jan) == expected)
    }

    @Test
    func theLongestListedNameWinsAndADeletedAccountStaysPlain() throws {
        let dotted = #"{"username":"jan.","user":{"id":"u2","username":"jan.","name":null,"image":null}}"#
        let deleted = #"{"username":"ola","user":{"id":"u3","username":null,"name":null,"image":null}}"#

        #expect(try Self.links(in: "@jan. @ola", mentions: [Self.jan, dotted, deleted].joined(separator: ",")) == ["@jan.>jan."])
    }
}
