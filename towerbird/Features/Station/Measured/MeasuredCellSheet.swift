import SwiftUI

struct MeasuredCellSheet: View {
    let subject: MeasuredCellSubject
    let showCoverage: (MeasuredCell) -> Void
    let close: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var colorScheme
    @State private var metric = CoverageMetric.level
    @State private var isExpanded = false

    var body: some View {
        FittedSheet(isExpanded: $isExpanded) {
            SheetTitleBar(title: { MeasuredCellTitle(subject, catalog: app.catalog) }, close: close)
        } content: {
            MeasuredCellDetails(subject: subject, metric: metric, isDark: colorScheme == .dark, pickMetric: { metric = $0 }) { measured in
                showCoverageButton(measured)
            }
        }
    }

    private func showCoverageButton(_ measured: MeasuredCell?) -> some View {
        Button { measured.map(showCoverage) } label: {
            Label("Show coverage on the map", systemImage: "map.fill")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
        }
        .glassProminentButtonStyle()
        .buttonBorderShape(.capsule)
        .allowsHitTesting(measured != nil)
        .accessibilityHidden(measured == nil)
        .padding(.horizontal, 16)
    }
}
