import SwiftUI

struct CoverageSheet: View {
    let isDark: Bool
    let close: () -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        let store = app.mapStore
        let shown = store.observed.coverage.shown
        FittedSheet(
            contentID: shown?.ready?.cell?.id,
            keepsBackgroundInteractive: true,
            isExpanded: Bindable(store).isPanelExpanded,
            didFit: { store.coverageSheetDidFit($0) },
            didFitPanel: { store.panelContent(.tool(.coverage), didFit: $0) }
        ) {
            if let shown { header(shown) }
        } content: {
            if let shown { content(shown) }
        }
        .onDisappear { store.coverageSheetDidFit(nil) }
    }

    @ViewBuilder
    private func header(_ shown: ShownCoverage) -> some View {
        if let station = shown.station, let ready = shown.ready, let cell = ready.cell {
            SheetTitleBar(title: {
                MeasuredCellTitle(azimuth: cell.azimuth, rat: cell.rat, value: cell.measured.value(for:), band: ready.band.name, brand: station.brand, station: station.title, direction: cell.measuredDirection)
            }, close: close, back: { app.mapStore.pickCoverageCell(nil) })
        } else {
            SheetTitleBar(title: { stationTitle(shown.station) }, close: close)
        }
    }

    private func stationTitle(_ station: CoverageStation?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Measured coverage")
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let station {
                CoverageStationName(brand: station.brand, title: station.title)
                if let days = station.sightings?.summary {
                    Text(verbatim: days)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ shown: ShownCoverage) -> some View {
        if let station = shown.station, let ready = shown.ready, let cell = ready.cell {
            VStack(alignment: .leading, spacing: 24) {
                CoverageCellLegend(cell: cell.measured, metric: ready.metric, isZoomedOut: shown.isZoomedOut, isDark: isDark) {
                    app.mapStore.observed.coverage.pickMetric($0)
                }
                .endsRestingSheet()
                MeasuredCellContents(
                    cell: cell.measured,
                    owner: station.owner(measured: ready.bands.flatMap(\.cells).map(\.measured)),
                    azimuth: cell.azimuth,
                    databaseCell: station.record?.databaseCell(of: cell.measured),
                    station: station.coordinate,
                    metric: ready.metric,
                    isDark: isDark
                )
            }
        } else {
            CoverageStationCells(coverage: shown, isDark: isDark)
        }
    }
}
