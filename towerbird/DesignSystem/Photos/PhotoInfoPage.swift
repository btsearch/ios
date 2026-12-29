import SwiftUI

struct PhotoInfoPage: View {
    let item: PhotoViewer.Item
    let stationLine: PhotoStationLine?
    let bottomInset: CGFloat
    @Binding var position: ScrollPosition
    let close: () -> Void
    var cardColor = Color(uiColor: .secondarySystemBackground)

    @Environment(\.openURL) private var openURL
    @State private var scrollInsets = EdgeInsets()

    private static let cardRadius: CGFloat = 26
    private static let pullToClose: CGFloat = 70

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let note = item.note {
                    card {
                        Text(verbatim: note)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                card {
                    authorRow
                    if let uploadedAt = item.uploadedAt {
                        Divider()
                        row("Uploaded", value: Formatting.fullDateTime(uploadedAt))
                    }
                    if let takenAt = item.takenAt {
                        Divider()
                        row("Taken", value: Formatting.monthYear(takenAt, month: .wide))
                    }
                    if let width = item.width, let height = item.height, width > 0, height > 0 {
                        Divider()
                        row("Resolution", value: "\(width) × \(height)")
                    }
                }
                if let stationLine {
                    card {
                        Text(stationLine.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel(stationLine.spokenText)
                    }
                }
                if let url = item.fullURL ?? item.url {
                    card {
                        Button("Open Original", systemImage: "arrow.up.right.square") { openURL(url) }
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, max(bottomInset - scrollInsets.bottom, 0) + 16)
        }
        .scrollPosition($position)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: EdgeInsets.self) { $0.contentInsets } action: { scrollInsets = $1 }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top < -Self.pullToClose
        } action: { _, isPulled in
            if isPulled { close() }
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor, in: .rect(cornerRadius: Self.cardRadius, style: .continuous))
    }

    private func row(_ title: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(verbatim: value)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var authorRow: some View {
        let username = item.author?.shownUsername
        let name = item.author?.shownName
        let shownName = name == username ? nil : name
        HStack(spacing: 10) {
            AvatarView(url: item.author?.avatarURL, name: name ?? username ?? "?", size: 36)
            VStack(alignment: .leading, spacing: 0) {
                if username == nil, shownName == nil {
                    Text("Deleted account")
                }
                if let shownName {
                    Text(verbatim: shownName)
                }
                if let username {
                    Text(verbatim: "@\(username)")
                        .foregroundStyle(shownName == nil ? Color.primary : Color.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
