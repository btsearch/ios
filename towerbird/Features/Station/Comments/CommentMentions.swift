import SwiftUI

enum MentionLink {
    private static let scheme = "mention"

    static func url(username: String) -> URL? { URL(string: "\(scheme):///\(username.urlPathSegment)") }

    static func username(in url: URL) -> String? { url.scheme == scheme ? url.lastPathComponent : nil }
}

extension Comment {
    var linkedContent: AttributedString {
        var text = AttributedString(content)
        guard let mentions, !mentions.isEmpty else { return text }
        let usernames = Dictionary(mentions.map { ($0.username, $0.user.shownUsername) }, uniquingKeysWith: { first, _ in first })
        let pattern = /(^|[^\p{L}\p{N}._\/@\-])@([\p{L}\p{N}._\-]+)/.matchingSemantics(.unicodeScalar)
        for match in content.matches(of: pattern) {
            var name = match.output.2
            while usernames[name.lowercased()] == nil, let last = name.last, "._-".contains(last) { name.removeLast() }
            guard let username = usernames[name.lowercased()] ?? nil,
                  let range = Range(content.unicodeScalars.index(before: name.startIndex)..<name.endIndex, in: text)
            else { continue }
            text[range].link = MentionLink.url(username: username)
        }
        return text
    }
}

extension View {
    func opensMentions() -> some View {
        modifier(OpensMentions())
    }
}

private struct OpensMentions: ViewModifier {
    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        content.environment(\.openURL, OpenURLAction { url in
            guard let username = MentionLink.username(in: url) else { return .systemAction }
            app.push(.user(username: username))
            return .handled
        })
    }
}
