import SwiftUI

struct AboutView: View {
    @Environment(AppModel.self) private var app
    @ScaledMetric private var iconWidth: CGFloat = 28

    var body: some View {
        WordmarkPage(spansWindow: app.window.hasBarsOnTop) {
            Text(Bundle.main.versionTitle)
                .opacity(0.84)
                .padding(.top, 14)
        } content: {
            VStack(spacing: 0) {
                linkRow(app.server.webURL, systemImage: "safari") { Text(verbatim: app.server.host) }
                Divider().padding(.leading, 16)
                linkRow(app.server.contactPage, systemImage: "envelope") { Text("Contact") }
                Divider().padding(.leading, 16)
                linkRow(URL(string: "https://github.com/btsearch/ios")!, systemImage: "chevron.left.forwardslash.chevron.right") { Text("Source Code") }
            }
            .modifier(CardBackground(surface: .grouped))
            .clipShape(.card)
            .padding(.horizontal, 16)
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func linkRow(_ url: URL, systemImage: String, title: () -> Text) -> some View {
        Link(destination: url) {
            ExternalLinkLabel {
                Label(title: title) {
                    Image(systemName: systemImage)
                        .frame(width: iconWidth)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(minHeight: 56)
            .contentShape(.rect)
        }
        .buttonStyle(.cardRow)
    }
}
