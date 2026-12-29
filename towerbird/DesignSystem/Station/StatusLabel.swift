import SwiftUI

struct StatusLabel: Hashable {
    let title: String
    let tint: Color
    let explanation: String?
}

extension StatusLabel {
    init(_ status: StationStatus, explanation: String? = nil) {
        self.init(title: status.title, tint: status.tint, explanation: explanation)
    }

    init(_ station: Station) {
        self.init(station.status, explanation: station.statusExplanation)
    }

    init?(_ site: OfficialSite) {
        guard let title = site.statusTitle else { return nil }
        self.init(title: title, tint: site.statusTint, explanation: site.statusExplanation)
    }

    static func flagged(_ station: Station) -> StatusLabel? {
        station.status == .active ? nil : StatusLabel(station)
    }

    static func flagged(_ site: OfficialSite) -> StatusLabel? {
        site.isInService ? nil : StatusLabel(site)
    }
}

struct StatusTag: View {
    let label: StatusLabel

    var body: some View {
        Text(verbatim: label.title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(label.tint)
            .lineLimit(1)
            .fixedSize()
            .optionalHelp(label.explanation)
    }
}

struct StationStatusBadge: View {
    let label: StatusLabel

    static let font = Font.subheadline.weight(.semibold)

    var body: some View {
        Text(verbatim: label.title)
            .font(Self.font)
            .foregroundStyle(label.tint)
            .lineLimit(1)
            .fixedSize()
            .tooltip(label.explanation)
    }
}

struct PlaceStatusText: View {
    let place: Text
    let status: StatusLabel?

    var body: some View {
        if let status {
            Text("\(place) \(Text(statusRun(status)))")
                .tint(status.tint)
                .tooltipLinks(status.explanation)
        } else {
            place
        }
    }

    private func statusRun(_ status: StatusLabel) -> AttributedString {
        var run = AttributedString(status.title.replacingOccurrences(of: " ", with: "\u{00A0}"))
        run.font = StationStatusBadge.font
        run.foregroundColor = status.tint
        if status.explanation != nil { run.linkToTooltip() }
        return run
    }
}
