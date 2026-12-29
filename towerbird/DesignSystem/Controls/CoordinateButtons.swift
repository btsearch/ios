import CoreLocation
import SwiftUI

extension String {
    static var coordinatesLabel: String {
        String(localized: "label-coordinates", defaultValue: "Coordinates", comment: "Label of a place's coordinates, read before their value")
    }
}

struct CoordinatesRow: View {
    let coordinate: CLLocationCoordinate2D
    var precisionMeters: Int?
    var isApproximate = false

    @Environment(\.coordinateFormat) private var coordinateFormat
    @Environment(\.unitSystem) private var units
    @State private var copied = false

    var body: some View {
        Button {
            UIPasteboard.general.string = Formatting.rawCoordinate(coordinate)
            copied = true
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    label
                        .foregroundStyle(.primary)
                    Spacer(minLength: isApproximate ? 0 : 12)
                    VStack(alignment: .trailing, spacing: 2) {
                        value
                            .foregroundStyle(.secondary)
                        precision
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    label
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    value
                        .foregroundStyle(.primary)
                    precision
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Copies the coordinates.")
        .copiedFeedback($copied)
    }

    private var label: Text {
        Text(verbatim: .coordinatesLabel)
    }

    private var formatted: String { coordinateFormat.format(coordinate) }

    private var value: some View {
        HStack(spacing: 8) {
            Text(verbatim: isApproximate ? "≈ \(formatted)" : formatted)
                .font(.subheadline.monospaced())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityLabel(isApproximate ? String(localized: "Approximately \(formatted)") : formatted)
            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var precision: some View {
        if let precisionMeters {
            Text("Position accurate to about \(Formatting.height(Double(precisionMeters), units: units))", comment: "How precisely the register places a station, under its coordinates, such as Position accurate to about 50 m")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct DirectionsButton: View {
    enum Style {
        case inline, fullWidth
    }

    let coordinate: CLLocationCoordinate2D
    var style: Style = .inline

    @Environment(\.directionsApp) private var directionsApp
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let url = directionsApp.url(to: coordinate) { openURL(url) }
        } label: {
            let label = Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
            switch style {
            case .inline:
                label.foregroundStyle(.tint)
            case .fullWidth:
                label.frame(maxWidth: .infinity)
            }
        }
    }
}
