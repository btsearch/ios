import SwiftUI

struct OfficialSourceCredit: View {
    let source: OfficialSource

    @Environment(\.openURL) private var openURL

    var body: some View {
        if let attribution = source.attribution {
            let line = Text(credit(attribution: attribution, linkMark: " ↗"))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .accessibilityLabel(credit(attribution: attribution, linkMark: "").spokenWithCommas)
            if let homepage {
                line
                    .accessibilityAddTraits(.isLink)
                    .accessibilityAction { openURL(homepage) }
            } else {
                line
            }
        }
    }

    private var homepage: URL? {
        source.homepageUrl.flatMap(URL.init(string:))
    }

    private func credit(attribution: String, linkMark: String) -> AttributedString {
        var link: AttributedString?
        if let homepage, let host = homepage.host() {
            link = AttributedString((host.hasPrefix("www.") ? String(host.dropFirst(4)) : host) + linkMark)
            link?.link = homepage
        }
        var text = AttributedString.gapJoined([AttributedString(attribution), link])
        if let note = source.coverageNote {
            text += AttributedString("\n" + note)
        }
        return text
    }
}
