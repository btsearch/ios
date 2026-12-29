import SwiftUI

struct HiddenContentView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ConcealedList(
            wording: .init(
                title: "Hidden Content",
                systemImage: "eye.slash",
                footer: "Hidden only for you.",
                failure: "Couldn't Load Hidden Content",
                empty: "You Have No Hidden Content",
                emptyHint: "You can hide a comment from the menu next to it.",
                signInHint: "Hiding comments was added since you last signed in. Sign in again to see what you've hidden.",
                reveal: "Show"
            ),
            fetch: { try await app.service.hiddenContent().filter { $0.targetType != .other } },
            reveal: { try await app.moderation.setHidden(false, $0.id) }
        ) { (content: HiddenContent) in
            SettingsIcon(systemImage: content.targetType == .list ? "list.star" : "text.bubble.fill", color: .gray)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: content.excerpt ?? "")
                kind(of: content)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func kind(of content: HiddenContent) -> Text {
        if content.targetType == .list { return Text("List", comment: "Kind of hidden content") }
        guard let station = content.station else { return Text("Comment", comment: "Kind of hidden content") }
        let name = [station.operatorId.map { app.catalog.operatorName($0) }, station.displayID].compactMap { $0 }.joined(separator: " ")
        return Text("Comment, \(name)", comment: "Hidden comment and the station it is on")
    }
}
