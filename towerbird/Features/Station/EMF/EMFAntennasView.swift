import SwiftUI

struct EMFAntennasRoute: Hashable {
    let subject: StationSubject
    let reports: [EMFReport]
    let reportURL: String
}

struct EMFAntennasView: View {
    let subject: StationSubject

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @Environment(\.openURL) private var openURL
    @State private var model: EMFAntennasModel

    private static let topAnchor = "top"

    init(route: EMFAntennasRoute) {
        subject = route.subject
        _model = State(initialValue: EMFAntennasModel(target: route.subject.target, reports: route.reports, shownURL: route.reportURL))
    }

    var body: some View {
        let content = model.content
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    reportBar(isReady: content.isReady)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 16)
                        .id(Self.topAnchor)

                    switch content {
                    case .loading:
                        loading
                    case let .failed(failure):
                        failed(failure)
                    case .empty:
                        empty
                    case let .ready(table):
                        tableView(table)
                    }
                }
                .padding(.bottom, 32)
            }
            .onChange(of: model.shownURL) {
                proxy.scrollTo(Self.topAnchor, anchor: .top)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .stationSubpageTitle("Station antennas", subject: subject)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Open Report", systemImage: "arrow.up.forward.square") { openReport(model.shownURL) }
            }
        }
        .task(id: model.shownURL) { await model.load(model.shownURL, records: app.records) }
        .task(id: model.comparisonURL) {
            if let url = model.comparisonURL { await model.load(url, records: app.records) }
        }
    }

    private var brandColor: Color { app.catalog.brand(forOperatorID: subject.operatorID).color }

    private func openReport(_ url: String) {
        if let resolved = app.server.uploadURL(url) { openURL(resolved) }
    }

    private func retry(_ url: String) {
        Task { await model.load(url, records: app.records, force: true) }
    }

    private func reportBar(isReady: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FlowLayout(spacing: 8, lineSpacing: 8) {
                reportPicker
                if model.isLatest(model.shownURL) {
                    Text("Latest")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                        .frame(minHeight: 34)
                }
                if let older = model.olderReport {
                    FilterChip("Changes since \(older.measuredOn.formatted(date: .abbreviated, time: .omitted))", isOn: model.isComparing) {
                        model.isComparing.toggle()
                    } leading: {
                        if model.comparison == .loading {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(model.isComparing ? .white : nil)
                        } else {
                            Image(systemName: "clock.arrow.circlepath")
                        }
                    }
                    .disabled(!isReady)
                }
            }
            if let laboratory = model.laboratoryName {
                Text(laboratory)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private var reportPicker: some View {
        let date = model.shownDate.map { $0.formatted(date: .long, time: .omitted) }
        if let index = model.shownIndex, model.reports.count > 1, let date {
            let position = Text("\(date), \(index + 1) of \(model.reports.count)", comment: "The report shown, then its place among the station's laboratory reports")
            Menu {
                Picker("Report", selection: Binding(get: { model.shownURL }, set: { model.showReport($0) })) {
                    ForEach(model.reports) { report in
                        VStack {
                            Text(report.measuredOn.formatted(date: .long, time: .omitted))
                            if let subtitle = menuSubtitle(report, isLatest: model.isLatest(report.url)) {
                                Text(subtitle)
                            }
                        }
                        .tag(report.url)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    position
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 12)
                .frame(minHeight: 34)
                .background(Color(uiColor: .tertiarySystemFill), in: .capsule)
                .contentShape(.capsule)
            }
            .accessibilityLabel(Text("Report"))
            .accessibilityValue(position)
        } else if let date {
            Text(date)
                .font(.headline)
                .frame(minHeight: 34)
        }
    }

    private func menuSubtitle(_ report: EMFAntennasModel.LabReport, isLatest: Bool) -> String? {
        String.commaJoined(isLatest ? String(localized: "Latest") : nil, report.laboratoryName).nonBlankValue
    }

    private var loading: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Reading the antenna table from the report…")
                .font(.headline)
            Text("Opening a report for the first time takes longer.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.top, 48)
    }

    private func failed(_ failure: EMFAntennasModel.Failure) -> some View {
        ContentUnavailableView {
            Label(failureTitle(failure), systemImage: failure.isOffline ? "wifi.slash" : "exclamationmark.triangle")
        } description: {
            Text(failureMessage(failure))
        } actions: {
            Button("Try Again") { retry(model.shownURL) }
                .glassProminentButtonStyle()
            Button("Open Report") { openReport(model.shownURL) }
        }
        .padding(.top, 12)
    }

    private func failureTitle(_ failure: EMFAntennasModel.Failure) -> LocalizedStringKey {
        switch failure {
        case .limit: "Too Many Reports at Once"
        case .unavailable: "SI2PEM Isn't Responding"
        case .offline, .other: "Couldn't Read the Antenna Data"
        }
    }

    private func failureMessage(_ failure: EMFAntennasModel.Failure) -> String {
        switch failure {
        case let .limit(retryAfter): Self.limitMessage(retryAfter)
        case .unavailable: String(localized: "Couldn't download the report from SI2PEM. Try again in a moment or open the report itself.")
        case let .offline(message): message
        case .other: String(localized: "Couldn't download the report or read its antenna table. Try again or open the report itself.")
        }
    }

    private var empty: some View {
        ContentUnavailableView {
            Label("No Antenna Data", systemImage: "antenna.radiowaves.left.and.right.slash")
        } description: {
            Text("This report has no antennas to show.")
        } actions: {
            Button("Open Report") { openReport(model.shownURL) }
                .glassButtonStyle()
            if let alternative = model.alternativeReport {
                Button("Show the Report from \(alternative.measuredOn.formatted(date: .long, time: .omitted))") {
                    model.showReport(alternative.url)
                }
            }
        }
        .padding(.top, 12)
    }

    private func tableView(_ table: AntennaTable) -> some View {
        let selected = model.selectedDirection.flatMap { direction in table.groups.first { $0.direction == direction } }
        let shown = selected.map { [$0] } ?? table.groups

        return VStack(alignment: .leading, spacing: 0) {
            overview(table)

            listHead(table, selected: selected)
                .padding(.horizontal, 20)
                .padding(.top, 22)

            ForEach(shown) { group in
                groupHeader(group)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 7)
                CardSection {
                    ForEach(group.antennas) { row in
                        EMFAntennaRowView(row: row, tiltScale: table.tiltScale)
                    }
                }
            }

            if selected == nil, let removed = table.comparison?.removed, !removed.isEmpty {
                removedLine(removed)
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
            }
        }
    }

    private func overview(_ table: AntennaTable) -> some View {
        let directions = table.groups.compactMap { group in
            group.direction.map { AzimuthCompass.Direction(azimuth: $0) }
        }
        let heights = table.heights.map { "\(Formatting.height($0.meters, units: units, fractionDigits: 0...2)) (\($0.count))" }.joined(separator: ", ")

        return CardSection {
            VStack(spacing: 10) {
                if !directions.isEmpty {
                    AzimuthCompass(
                        directions: directions,
                        color: brandColor,
                        selection: $model.selectedDirection
                    )
                }
                if !heights.isEmpty {
                    Text("Antenna heights: \(heights)", comment: "The heights with how many antennas each: 25 m (3), 20 m (2)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }

    private func listHead(_ table: AntennaTable, selected: AntennaTable.Group?) -> some View {
        let count = selected.map { String(localized: "\($0.antennas.count) of \(table.antennaCount) antennas") } ?? String(localized: "\(table.antennaCount) antennas")
        let directions = table.directionCount > 0 ? String(localized: "\(table.directionCount) directions") : nil

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Text(verbatim: .commaJoined(count, directions))
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                if let selected {
                    Button("Direction \(AntennaTable.title(of: selected.direction))", systemImage: "xmark") {
                        withAnimation(.snappy) { model.selectedDirection = nil }
                    }
                    .font(.footnote.weight(.semibold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .accessibilityHint("Shows all directions.")
                }
            }
            comparisonLine(table)
        }
    }

    @ViewBuilder
    private func comparisonLine(_ table: AntennaTable) -> some View {
        switch model.comparison {
        case .ready?:
            if let comparison = table.comparison {
                Label {
                    Text(verbatim: Self.summary(comparison))
                } icon: {
                    Image(systemName: "clock.arrow.circlepath")
                }
                .font(.footnote)
                .foregroundStyle(.orange)
            }
        case let .failed(failure, canRetry)?:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: Self.comparisonFailureMessage(failure))
                    .foregroundStyle(.red)
                if canRetry, let url = model.comparisonURL {
                    Button("Try Again") { retry(url) }
                        .fontWeight(.semibold)
                }
            }
            .font(.footnote)
        case .loading?, nil:
            EmptyView()
        }
    }

    private static func limitMessage(_ retryAfter: TimeInterval?) -> String {
        APIError.rateLimited(retryAfter: retryAfter).localizedDescription
    }

    private static func comparisonFailureMessage(_ failure: EMFAntennasModel.Failure) -> String {
        if case let .limit(retryAfter) = failure { return limitMessage(retryAfter) }
        return String(localized: "Couldn't read the older report to compare.")
    }

    private static func summary(_ comparison: AntennaTable.Comparison) -> String {
        guard comparison.hasChanges else { return String(localized: "no changes", comment: "Compared with the older EMF report, no antenna changed") }
        var parts: [String] = []
        if comparison.added > 0 { parts.append(String(localized: "\(comparison.added) new antennas")) }
        if comparison.changed > 0 { parts.append(String(localized: "\(comparison.changed) changed", comment: "Antennas whose EIRP or tilt changed since the older EMF report")) }
        if !comparison.removed.isEmpty { parts.append(String(localized: "\(comparison.removed.count) removed")) }
        return .commaJoined(parts)
    }

    private func groupHeader(_ group: AntennaTable.Group) -> some View {
        HStack(spacing: 8) {
            if let direction = group.direction {
                AzimuthMark(azimuth: direction, color: brandColor)
            }
            Text(verbatim: AntennaTable.title(of: group.direction))
                .font(.subheadline.weight(.semibold))
            Text("\(group.antennas.count) antennas")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            if !group.frequencies.isEmpty {
                Text(verbatim: group.frequencies.map(EMFFormat.frequency).joined(separator: " ") + " MHz")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func removedLine(_ removed: [AntennaTable.Removed]) -> some View {
        let items = removed.map { antenna in
            let name = [antenna.manufacturer, antenna.model ?? String(localized: "Unknown antenna model")].compactMap { $0 }.joined(separator: " ")
            let direction: String? = switch antenna.direction {
            case .omni?: String(localized: "emf-omni-short", defaultValue: "omnidirectional", comment: "A removed antenna's direction in a list: Kathrein 742215 (omnidirectional, 20 m)")
            case let azimuth?: azimuth.title
            case nil: nil
            }
            let details = String.commaJoined(direction, Formatting.height(antenna.heightMeters, units: units, fractionDigits: 0...2))
            return "\(name) (\(details))"
        }
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "minus.circle")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text("Not in this report: \(items.joined(separator: ", "))")
                .foregroundStyle(.secondary)
        }
        .font(.footnote)
    }
}

private extension EMFAntennasModel.Content {
    var isReady: Bool {
        if case .ready = self { return true }
        return false
    }
}

private extension EMFAntennasModel.Failure {
    var isOffline: Bool {
        if case .offline = self { return true }
        return false
    }
}
