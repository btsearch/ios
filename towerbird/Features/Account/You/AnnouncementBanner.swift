import SwiftUI

struct AnnouncementSection: View {
    let announcement: SiteSettings.Announcement

    @AppStorage private var dismissedMessage: String

    init(_ announcement: SiteSettings.Announcement, server: Server) {
        self.announcement = announcement
        _dismissedMessage = AppStorage(wrappedValue: "", server.storage.key(.dismissedAnnouncement))
    }

    var body: some View {
        if announcement.isEnabled,
           let message = announcement.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty,
           dismissedMessage != message {
            Section {
                AnnouncementBanner(kind: announcement.kind, message: message) {
                    withAnimation { dismissedMessage = message }
                }
            }
        }
    }
}

struct AnnouncementCard: View {
    let announcement: SiteSettings.Announcement
    let server: Server

    var body: some View {
        AnnouncementSection(announcement, server: server)
            .padding(16)
            .background(announcement.kind.tint.opacity(0.12), in: .card)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .card)
    }
}

private extension SiteSettings.Announcement.Kind {
    var tint: Color {
        switch self {
        case .info: Color.accentColor
        case .warning: Color.orange
        case .error: Color.red
        }
    }

    var symbol: String {
        switch self {
        case .info: "info.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "exclamationmark.octagon.fill"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .info: "Announcement"
        case .warning: "Warning"
        case .error: "Service issue"
        }
    }
}

struct AnnouncementBanner: View {
    let kind: SiteSettings.Announcement.Kind
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: kind.symbol)
                .font(.title3)
                .foregroundStyle(kind.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(kind.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                ExpandableText(Text(Self.linked(message)).font(.subheadline).foregroundStyle(.primary), collapsedLines: 4, buttonFont: .subheadline.weight(.semibold))
                    .tint(kind.tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.secondary)
                    .frame(width: 28, height: 28)
                    .background(Color(uiColor: .tertiarySystemFill), in: .circle)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Dismiss announcement")
        }
        .padding(.vertical, 4)
        .listRowBackground(kind.tint.opacity(0.12))
        .accessibilityElement(children: .contain)
    }

    private static let linkDetector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    private static func linked(_ text: String) -> AttributedString {
        var attributed = AttributedString(text)
        guard let linkDetector else { return attributed }
        for match in linkDetector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let url = match.url,
                  let range = Range(match.range, in: text),
                  let lower = AttributedString.Index(range.lowerBound, within: attributed),
                  let upper = AttributedString.Index(range.upperBound, within: attributed)
            else { continue }
            attributed[lower..<upper].link = url
            attributed[lower..<upper].underlineStyle = Text.LineStyle.single
        }
        return attributed
    }
}
