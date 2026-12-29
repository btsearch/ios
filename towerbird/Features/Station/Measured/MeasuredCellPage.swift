import SwiftUI

struct MeasuredCellPage: View {
    let subject: MeasuredCellSubject

    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let store = app.mapStore
        let isDark = settings.basemap(in: colorScheme).isDark
        let coverage = store.observed.coverage.shown
        let metric = metric(of: coverage)
        VStack(spacing: 0) {
            SheetTitleBar(title: { MeasuredCellTitle(subject, catalog: app.catalog) }, close: { store.select(nil) }, back: { dismiss() })
            ScrollView {
                MeasuredCellDetails(
                    subject: subject,
                    metric: metric,
                    isDark: isDark,
                    spacing: 24,
                    didFind: { _ = store.showBesidePanel(subject.coverage(cellID: $0.id)) }
                ) { measured in
                    if let measured {
                        CoverageCellLegend(cell: measured, metric: metric, isZoomedOut: coverage?.isZoomedOut == true, isDark: isDark) {
                            store.observed.coverage.pickMetric($0)
                        }
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .steadyTextColors()
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    private func metric(of coverage: ShownCoverage?) -> CoverageMetric {
        guard let ready = coverage?.ready, let cell = ready.cell, subject.isMeasured(by: cell.measured) else { return .level }
        return ready.metric
    }
}
