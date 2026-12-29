import SwiftUI

struct MeasuredCellPlaceholder: View {
    private static let signal = SignalByDistance([.init(fromMeters: 0, toMeters: 250, meanDbm: -90, meanSinrDb: nil)], metric: .level, rat: .lte)

    var body: some View {
        MeasuredCard {
            EmptyView()
        } header: {
            MeasuredSignalHeader {
                MeasuredCardTitle("Signal by distance")
            } chart: {
                // The real chart, hidden, so the sheet opens at its final height
                Self.signal.map { SignalByDistanceView(signal: $0, isDark: false) }
                    .hidden()
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(.quaternary)
                            .overlay { ProgressView() }
                    }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading measurements")
    }
}
