import SwiftUI

struct StationCellsView: View {
    let sections: [CellSection]
    var networks: StationNetworks?
    let cellOnMap: (ShownCoverage) -> Int?
    @Binding var collapsedGroups: Set<CellGroup.Key>
    let openCell: ((Cell) -> Void)?

    @Environment(AppModel.self) private var app
    @Environment(\.isBesideMap) private var isBesideMap

    var body: some View {
        if sections.isEmpty {
            CardSection {
                Text("No cells yet")
                    .foregroundStyle(.secondary)
            }
        } else {
            ForEach(sections, id: \.rat) { section in
                CellRatSection(section: section, networks: networks, collapsedGroups: $collapsedGroups, openCell: openCell)
            }
            .environment(\.cellOnMap, isBesideMap ? app.mapStore.observed.coverage.shown.flatMap(cellOnMap) : nil)
        }
    }
}

extension EnvironmentValues {
    @Entry var cellOnMap: Int?
}

private struct CellRatSection: View {
    let section: CellSection
    let networks: StationNetworks?
    @Binding var collapsedGroups: Set<CellGroup.Key>
    let openCell: ((Cell) -> Void)?

    var body: some View {
        let commonNetworks = networks?.sharedByAll(section.cells) ?? []
        VStack(alignment: .leading, spacing: 8) {
            CellSectionHeader(rat: section.rat, count: section.count, sharedLine: section.sharedLine) {
                if !commonNetworks.isEmpty {
                    HStack(spacing: 6) {
                        Text("Also for")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        SharedNetworksButton.technology(commonNetworks, rat: section.rat.name)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            VStack(spacing: 0) {
                ForEach(section.groups) { group in
                    BandGroupRow(group: group, showsNode: section.hasSeveralNodes, cellNetworks: commonNetworks.isEmpty ? cellNetworks(group) : [:], isExpanded: isExpanded(group.id), openCell: openCell)
                    if group.id != section.groups.last?.id {
                        Divider().padding(.leading, BandGroupRow.contentInset)
                    }
                }
            }
            .clipShape(.card)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .card)
            .padding(.horizontal, 16)
        }
    }

    private func isExpanded(_ group: CellGroup.Key) -> Binding<Bool> {
        Binding {
            !collapsedGroups.contains(group)
        } set: { isExpanded in
            if isExpanded { collapsedGroups.remove(group) } else { collapsedGroups.insert(group) }
        }
    }

    private func cellNetworks(_ group: CellGroup) -> [Int: [SharedNetwork]] {
        guard let networks else { return [:] }
        return Dictionary(group.cells.map { ($0.id, networks.networks(of: $0)) }, uniquingKeysWith: { first, _ in first })
            .filter { !$0.value.isEmpty }
    }
}

private struct BandGroupRow: View {
    let group: CellGroup
    let showsNode: Bool
    let cellNetworks: [Int: [SharedNetwork]]
    @Binding var isExpanded: Bool
    let openCell: ((Cell) -> Void)?
    private let columns: [CellColumn]

    static let contentInset: CGFloat = 16

    init(group: CellGroup, showsNode: Bool, cellNetworks: [Int: [SharedNetwork]], isExpanded: Binding<Bool>, openCell: ((Cell) -> Void)?) {
        self.group = group
        self.showsNode = showsNode
        self.cellNetworks = cellNetworks
        _isExpanded = isExpanded
        self.openCell = group.cells.contains { $0.sightings?.lastDay != nil } ? openCell : nil
        columns = CellColumn.columns(for: group)
    }

    private var hasTable: Bool { !columns.isEmpty || !cellNetworks.isEmpty || group.hasNotes || openCell != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if hasTable {
                Button {
                    withAnimation(.snappy(duration: 0.25)) { isExpanded.toggle() }
                } label: {
                    summary
                }
                .buttonStyle(.plain)
                .accessibilityHint(expandHint)

                table
                    .frame(height: isExpanded ? nil : 0, alignment: .top)
                    .clipped()
                    .opacity(isExpanded ? 1 : 0)
                    .accessibilityHidden(!isExpanded)
            } else {
                summary
                    .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private var table: some View {
        if let openCell {
            MeasuredCellTable(cells: group.cells, columns: columns, networks: cellNetworks, hasNotesColumn: group.hasNotesColumn, open: openCell)
                .padding(.bottom, 10)
        } else {
            let grid = CellTable(cells: group.cells, columns: columns, networks: cellNetworks, showsNotes: group.hasNotes)
                .padding(.horizontal, Self.contentInset)
            ViewThatFits(in: .horizontal) {
                grid
                ScrollView(.horizontal) { grid }
                    .scrollIndicators(.hidden)
            }
            .padding(.bottom, 12)
        }
    }

    private var expandHint: LocalizedStringKey {
        isExpanded ? "Hides cell identifiers." : "Shows cell identifiers."
    }

    private var summary: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                title
                if !subtitle.isEmpty {
                    GapText(subtitle)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            Text("\(group.cells.count) cells")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize()
            if hasTable {
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 0 : -90))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(.rect)
    }

    private var title: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                bandLabel
                kind
                cellType
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    bandLabel
                    kind
                }
                cellType
            }
            VStack(alignment: .leading, spacing: 1) {
                bandLabel
                HStack(alignment: .firstTextBaseline, spacing: 6) { kind }
                cellType
            }
        }
    }

    @ViewBuilder
    private var kind: some View {
        if let duplex = group.duplex {
            Text(verbatim: duplex)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
        if group.rat == .nr, let mode = group.mode, mode != .other {
            Text(mode.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(mode == .sa ? Color.accentColor : Color.secondary)
        }
    }

    @ViewBuilder
    private var cellType: some View {
        if let type = group.cellType, type != .other {
            Text(verbatim: type.title.localizedLowercase)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var bandLabel: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: group.band?.frequencyText ?? String(localized: "band-unknown", defaultValue: "Unknown", comment: "A band in a station's cell list whose frequency isn't known"))
                .font(.body.weight(.semibold).monospaced())
            if let number = group.band?.numberText {
                Text(verbatim: number)
                    .font(.subheadline.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize()
    }

    private var subtitle: String {
        var parts: [String] = []
        if let channel = group.channel { parts.append("\(group.cells[0].channelLabel) \(channel)") }
        if !group.channels.isEmpty { parts.append("\(CellField.arfcn.label) \(group.channels.map { String($0) }.joined(separator: ", "))") }
        if !group.reportedBands.isEmpty { parts.append(String(localized: "announced as \(group.reportedBands.joined(separator: ", "))", comment: "Under a cell band the app doesn't know, the band numbers the cell itself sends, such as announced as B3, B20")) }
        if showsNode, let node = group.nodeLabel { parts.append(node) }
        if group.band?.isEGsm == true { parts.append("E-GSM") }
        return .gapJoined(parts)
    }
}
