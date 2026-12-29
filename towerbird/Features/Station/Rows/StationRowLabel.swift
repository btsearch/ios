import SwiftUI

struct StationRowLabel: View {
    let station: Station
    var freeText = ""
    var sortValue: String?
    var badgeSize: CGFloat = 32

    @Environment(Catalog.self) private var catalog

    var body: some View {
        let marks = SearchMarks(match: station.match, freeText: freeText)

        StationRowLayout(
            brand: catalog.brand(forOperatorID: station.operatorId),
            badgeSize: badgeSize,
            title: StationTitle(operatorName: catalog.operatorName(for: station), siteID: station.displayID, marks: marks.siteID),
            networkCode: catalog.networkCode(of: station),
            sortValue: sortValue,
            technologies: catalog.technologySummary(of: station, nameFont: .footnote.weight(.semibold))
        ) {
            if station.isConfirmed {
                ConfirmedSeal()
                    .font(.subheadline)
            }
            if let status = StatusLabel.flagged(station) {
                StatusTag(label: status)
            }
        } lines: {
            if let match = matchLine(networksIDMarks: marks.networksID) {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                    GapText(match)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            if let place = Self.placeLine(city: station.location?.city, address: station.location?.address, marks: marks.place) {
                Text(place)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } trailing: {
            EmptyView()
        }
        .padding(.vertical, 2)
    }

    static func placeLine(city: String?, address: String?, marks: [String] = []) -> AttributedString? {
        var line = AttributedString()
        if let city, !city.isEmpty {
            var town = AttributedString(city)
            town.font = .subheadline.weight(.semibold)
            town.foregroundColor = .primary
            line += SearchHighlight.marked(town, firstOf: marks, tint: .accentColor)
        }
        if let address, !address.isEmpty {
            if !line.characters.isEmpty { line += AttributedString(", ") }
            line += SearchHighlight.marked(address, firstOf: marks, tint: .accentColor)
        }
        return line.characters.isEmpty ? nil : line
    }

    private func matchLine(networksIDMarks: [String]) -> AttributedString? {
        guard let match = station.match, let field = match.knownField else { return nil }
        if field == .networksId, let label = catalog.networksIDLabel(for: station) {
            return AttributedString(catalog.identifierLabel(.networksId, of: station) + " ")
                + SearchHighlight.marked(label, firstOf: networksIDMarks, tint: .accentColor)
        }
        guard let value = match.value, !value.isEmpty, let label = matchLabel(field) else { return nil }
        var marked = AttributedString(value)
        marked.inlinePresentationIntent = .stronglyEmphasized
        marked.foregroundColor = Color.accentColor
        let cells = matchedCells(field, value: value).map { AttributedString($0) }
        return AttributedString.gapJoined([AttributedString(label + " ") + marked, cells])
    }

    private func matchLabel(_ field: SearchMatch.Field) -> String? {
        if let kind = field.identifierKind { return catalog.identifierLabel(kind, of: station) }
        switch field {
        case .cid, .longCid, .enbid, .eci, .gnbid, .nci: return FieldText.label(for: field.rawValue)
        case .siteId, .networksId, .networksName, .operatorName, .city, .address: return nil
        }
    }

    private func matchedCells(_ field: SearchMatch.Field, value: String) -> String? {
        let cells = (station.cells ?? []).filter { $0.identifier(for: field).map(String.init) == value }
        guard !cells.isEmpty else { return nil }
        let rats = Set(cells.map(\.rat))
        if rats.count == 1, let rat = rats.first { return String(localized: "\(cells.count) \(rat.name) cells") }
        return String(localized: "\(cells.count) cells")
    }
}
