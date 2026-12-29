import SwiftUI

struct AboutView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    AppMark(size: 76)
                    Text(verbatim: "BTSearch")
                        .font(.title2.bold())
                    Text(Bundle.main.versionTitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
            }

            Section {
                Link(destination: app.server.webURL) {
                    ExternalLinkLabel {
                        Label {
                            Text(verbatim: app.server.host)
                        } icon: {
                            Image(systemName: "safari")
                        }
                    }
                }
                Link(destination: app.server.contactPage) {
                    ExternalLinkLabel {
                        Label("Contact", systemImage: "envelope")
                    }
                }
                Link(destination: URL(string: "https://github.com/btsearch/btsearch")!) {
                    ExternalLinkLabel {
                        Label("Source Code", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                }
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}
