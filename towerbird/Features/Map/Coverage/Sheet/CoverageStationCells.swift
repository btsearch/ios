import SwiftUI

struct CoverageStationCells: View {
    let coverage: ShownCoverage
    let isDark: Bool

    @Environment(AppModel.self) private var app
    @Environment(\.cardSurface) private var surface

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let station = coverage.station, !coverage.tabs.isEmpty {
                NetworkPicker(tabs: tabs, selection: Binding(get: { station.id }, set: pickStation))
                    .padding(.horizontal, 16)
            }
            switch coverage.content {
            case .loading:
                CoverageLoadingRows()
            case .failed:
                SheetRetryRow(title: ShownCoverage.Note.failed.text) { app.mapStore.observed.coverage.retry() }
                    .padding(.horizontal, 20)
            case .empty:
                Text(ShownCoverage.Note.empty.text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
            case let .ready(ready):
                bands(ready)
                    .id(coverage.station?.id)
                rows(ready.band.cells)
                notes(ready.band)
            }
        }
    }

    private var tabs: [TrailsNetworkTabs.Tab] {
        coverage.tabs.map { station in
            let isAlone = coverage.tabs.count { $0.operatorName == station.operatorName } == 1
            return .init(id: station.id, name: isAlone ? station.operatorName ?? station.title : station.title, brand: station.brand)
        }
    }

    private func pickStation(_ id: Int) {
        guard let station = coverage.tabs.first(where: { $0.id == id }) else { return }
        app.mapStore.observed.coverage.pickStation(station.place)
    }

    private func bands(_ ready: ShownCoverage.Ready) -> some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(ready.bands) { band in
                        BandButton(isSelected: band.id == ready.band.id) {
                            app.mapStore.observed.coverage.pickBand(band.id)
                        } label: {
                            BandText(generation: band.label.generation, label: band.label.label, code: band.label.code, size: .large)
                        }
                        .id(band.id)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .onAppear { scroll.scrollTo(ready.band.id) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Bands")
        .sensoryFeedback(.selection, trigger: ready.band.id)
    }

    private func rows(_ cells: [CoverageCell]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(cells) { cell in
                Button { app.mapStore.pickCoverageCell(cell.id) } label: {
                    CoverageCellRow(cell: cell, isDark: isDark)
                }
                .buttonStyle(.cardRow)
                if cell.id != cells.last?.id {
                    Divider().padding(.leading, CoverageCellRow.dividerInset)
                }
            }
        }
        .clipShape(.card)
        .modifier(CardBackground(surface: surface))
        .padding(.horizontal, 16)
    }

    private func notes(_ band: CoverageBand) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if coverage.isZoomedOut { Text(ShownCoverage.Note.zoomedOut.text) }
            Text("The color shows the cell that served a place most often. The stronger the signal, the fuller the color.")
            if band.cells.contains(where: \.isDrawable) { Text("Tap a cell or its outline to see only that cell.") }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 20)
    }
}

private struct CoverageCellRow: View {
    let cell: CoverageCell
    let isDark: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let square: CGFloat = 12
    static let dividerInset: CGFloat = 16 + square + 12

    var body: some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        HStack(spacing: 12) {
            CoverageSquare(colorIndex: cell.colorIndex, side: Self.square, isDark: isDark)
            VStack(alignment: .leading, spacing: 1) {
                title
                if isLarge { people }
                if cell.isMissingFromDatabase {
                    problem("Not in the database", color: .caution)
                }
                if !cell.isDrawable {
                    problem("Too few measurements to draw its shape", color: .secondary)
                }
            }
            Spacer(minLength: 8)
            if !isLarge { people }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(minHeight: 48)
        .contentShape(.rect)
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verbatim: cell.name)
                .font(.body.weight(.semibold))
            if let physicalID = cell.physicalIDText {
                Text(verbatim: physicalID)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    private var people: some View {
        Text("\(cell.measured.personCount) people")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize()
    }

    private func problem(_ text: LocalizedStringKey, color: Color) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct CoverageLoadingRows: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { _ in
                    Capsule()
                        .frame(height: 31)
                }
            }
            RoundedRectangle.card
                .frame(height: 144)
        }
        .foregroundStyle(.quaternary)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ShownCoverage.Note.loading.text))
    }
}
