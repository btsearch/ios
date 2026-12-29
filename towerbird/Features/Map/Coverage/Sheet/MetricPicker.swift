import SwiftUI

struct MetricPicker: View {
    let rat: Rat
    let metric: CoverageMetric
    let pick: (CoverageMetric) -> Void

    var body: some View {
        let offered = CoverageMetric.offered(for: rat)
        if offered.count > 1 {
            Picker("Signal", selection: Binding(get: { metric }, set: pick)) {
                ForEach(offered, id: \.self) { metric in
                    Text(verbatim: metric.name).tag(metric)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
    }
}
