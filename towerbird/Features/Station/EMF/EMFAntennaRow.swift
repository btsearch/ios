import SwiftUI

struct EMFAntennaRowView: View {
    let row: AntennaTable.Row
    let tiltScale: AntennaTable.TiltScale

    @Environment(\.unitSystem) private var units

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(row.model ?? String(localized: "Unknown antenna model"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(row.model == nil ? Color.secondary : Color.primary)
                            .lineLimit(2)
                        if row.isNew {
                            Text("emf-antenna-new", comment: "Tag on an antenna that isn't in the older EMF report")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.green)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.14), in: .capsule)
                        }
                    }
                    if let manufacturer = row.manufacturer {
                        Text(manufacturer)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: Formatting.height(row.heightMeters, units: units, fractionDigits: 0...2))
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                    if let eirp = row.totalEirpWatts {
                        Text(verbatim: EMFFormat.watts(eirp))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text(verbatim: "EIRP \(EMFFormat.watts(eirp))"))
                    }
                    if let previous = row.previousEirpWatts {
                        Text("was \(EMFFormat.watts(previous))", comment: "An antenna's value in the older EMF report")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
            if row.lines.isEmpty {
                Text(verbatim: .missingValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(row.lines) { line in
                    EMFBandLineView(line: line, tiltScale: tiltScale)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct EMFBandLineView: View {
    let line: AntennaTable.BandLine
    let tiltScale: AntennaTable.TiltScale

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(clusters)
                    .font(.caption)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    Text(verbatim: line.measuredTilt.map(EMFFormat.degrees) ?? .missingValue)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .frame(minWidth: 36, alignment: .trailing)
                    HStack(spacing: 6) {
                        if let range = line.tiltRange {
                            if range.min != range.max {
                                TiltBar(range: range, measured: line.measuredTilt, scale: tiltScale)
                            }
                            Text(verbatim: Self.rangeText(range))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(width: 112, alignment: .leading)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tiltDescription)
            }
            if !line.previousTilts.isEmpty {
                Text("was \(EMFFormat.list(line.previousTilts.map(EMFFormat.degrees)))", comment: "An antenna's value in the older EMF report")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
            if !line.bandEirps.isEmpty {
                let items = line.bandEirps.map { eirp in
                    line.bandCount > 1 ? "\(EMFFormat.frequency(eirp.frequencyMhz)): \(EMFFormat.watts(eirp.watts))" : EMFFormat.watts(eirp.watts)
                }
                Text(verbatim: "EIRP \(items.joined(separator: ", "))")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var clusters: AttributedString {
        var text = AttributedString()
        for (index, cluster) in line.clusters.enumerated() {
            if index > 0 { text += AttributedString("  ") }
            if let generation = cluster.generation {
                var tag = AttributedString(generation)
                tag.font = .caption.bold()
                tag.foregroundColor = .secondary
                text += tag + AttributedString(" ")
            }
            text += AttributedString(cluster.frequencies.map(EMFFormat.frequency).joined(separator: " "))
        }
        return text
    }

    private var tiltDescription: String {
        let tilt = line.measuredTilt.map(EMFFormat.degrees) ?? .missingValue
        guard let range = line.tiltRange else { return String(localized: "Tilt \(tilt)") }
        return String(localized: "Tilt \(tilt), range \(Self.rangeText(range))")
    }

    static func rangeText(_ range: EMFAntennaReport.TiltRange) -> String {
        if range.min == range.max { return String(localized: "emf-tilt-fixed", defaultValue: "fixed", comment: "An antenna tilt that can't be adjusted") }
        let low = EMFFormat.number(range.min)
        let high = EMFFormat.number(range.max)
        if range.min >= 0 { return "\(low)–\(high)°" }
        return String(localized: "\(low) to \(high)°", comment: "A tilt range that goes below zero: -2 to 8°")
    }
}

private struct TiltBar: View {
    let range: EMFAntennaReport.TiltRange
    let measured: Double?
    let scale: AntennaTable.TiltScale

    var body: some View {
        Canvas { context, size in
            let span = scale.high - scale.low
            func x(_ value: Double) -> CGFloat { CGFloat(min(max((value - scale.low) / span, 0), 1)) * size.width }
            let barHeight: CGFloat = 4
            let top = (size.height - barHeight) / 2
            context.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: barHeight), cornerRadius: barHeight / 2), with: .color(Color.secondary.opacity(0.2)))
            let start = x(range.min)
            let end = max(x(range.max), start + 2)
            context.fill(Path(roundedRect: CGRect(x: start, y: top, width: end - start, height: barHeight), cornerRadius: barHeight / 2), with: .color(Color.accentColor.opacity(0.45)))
            if let measured {
                let center = CGPoint(x: x(measured), y: size.height / 2)
                context.fill(Path(ellipseIn: CGRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)), with: .color(Color.accentColor))
            }
        }
        .frame(width: 44, height: 8)
        .accessibilityHidden(true)
    }
}
