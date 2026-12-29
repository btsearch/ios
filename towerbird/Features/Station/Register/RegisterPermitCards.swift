import SwiftUI

struct PermitDirectionsCard: View {
    let permits: [Permit]
    let color: Color

    @Environment(\.unitSystem) private var units
    @State private var selectedDirection: Azimuth?

    var body: some View {
        let directions = PermitDirection.directions(for: permits)
        if !directions.isEmpty {
            card(directions)
        }
    }

    private func card(_ directions: [PermitDirection]) -> some View {
        let shown = directions.filter { selectedDirection == nil || $0.id == selectedDirection }
        let hasPending = directions.flatMap(\.rows).flatMap(\.bands).contains { !$0.isInService }
        let hasUnpointed = permits.contains { ($0.sectors ?? []).isEmpty }

        return CardSection("Azimuths") {
            AzimuthCompass(
                directions: directions.map { AzimuthCompass.Direction(azimuth: $0.azimuth, isIndoor: $0.isIndoor) },
                color: color,
                selection: $selectedDirection
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)

            ForEach(shown) { direction in
                directionRow(direction)
            }

            if hasPending || hasUnpointed {
                VStack(alignment: .leading, spacing: 4) {
                    if hasPending { Text("Dashed outline: band not in service yet.") }
                    if hasUnpointed { Text("Bands without published azimuths appear only in the permit list.") }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        } accessory: {
            if selectedDirection != nil {
                Button("All Directions") { withAnimation(.snappy) { selectedDirection = nil } }
                    .font(.footnote.weight(.semibold))
            } else {
                Text("\(directions.count) directions")
            }
        }
    }

    private func directionRow(_ direction: PermitDirection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) { selectedDirection = selectedDirection == direction.id ? nil : direction.id }
            } label: {
                HStack(spacing: 8) {
                    AzimuthMark(azimuth: direction.azimuth, color: color)
                    Text(direction.azimuth.title)
                        .font(.body.weight(.semibold).monospacedDigit())
                    if direction.isIndoor {
                        Label("Indoor", systemImage: "building.2")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .overlay { Capsule().strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 2])) }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selectedDirection == direction.id ? .isSelected : [])

            ForEach(direction.rows) { row in
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 0) {
                        Group {
                            if let height = row.height {
                                Text(Formatting.height(height, units: units, fractionDigits: 0...2))
                            } else {
                                Text(verbatim: .missingValue)
                                    .accessibilityLabel("No antenna height")
                            }
                        }
                        .font(.footnote.weight(.semibold).monospaced())
                        if let height = row.height, height < 0 {
                            Text("Underground")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(minWidth: 52, minHeight: 26, alignment: .leading)
                    FlowLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(row.bands, id: \.key) { band in
                            BandChip(generation: band.generation, label: band.name, isInService: band.isInService)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct RegisterPermitsCard: View {
    let permits: [Permit]
    let sourceName: String?

    var body: some View {
        if permits.isEmpty {
            Text(emptyText)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
        } else {
            CardSection(title) {
                ForEach(permits) { permit in
                    PermitListRow(permit: permit)
                }
            } accessory: {
                Text(listsBands ? String(localized: "\(permits.count) bands") : String(localized: "\(permits.count) permits"))
            }
        }
    }

    private var listsBands: Bool {
        permits.allSatisfy { $0.kind == .inventory }
    }

    private var title: String {
        switch (sourceName, listsBands) {
        case let (name?, true): String(localized: "\(name) bands", comment: "Card title: the bands an official register lists, such as UKE bands")
        case let (name?, false): String(localized: "\(name) permits", comment: "Card title: the permits from an official register, such as UKE permits")
        case (nil, true): String(localized: "Bands from the register")
        case (nil, false): String(localized: "Permits from the register")
        }
    }

    private var emptyText: String {
        if let sourceName {
            return String(localized: "This station has no \(sourceName) permits")
        }
        return String(localized: "This station has no permits in the register")
    }
}

private struct PermitListRow: View {
    let permit: Permit

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                BandChip(generation: permit.label?.rat?.generation, label: permit.label?.displayName ?? .missingValue, isInService: permit.isInService)
                if permit.isNew {
                    Text("New", comment: "Badge on a permit added in the last 30 days")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.15), in: .capsule)
                }
                Spacer(minLength: 8)
                expiry
            }
            Text([kindMark, permit.number].compactMap { $0 }.joined(separator: " "))
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .tooltip(kindTitle)
                .accessibilityLabel([kindTitle, permit.number].compactMap { $0 }.joined(separator: " "))
            if !permit.isInService {
                Text("Not in service yet")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            if let azimuths {
                Text(azimuths)
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    // UKE's Polish abbreviations, left untranslated
    private var kindMark: String? {
        switch permit.kind {
        case .permit?: "[P]"
        case .permitChange?: "[zmP]"
        default: nil
        }
    }

    private var kindTitle: String? {
        kindMark == nil ? nil : permit.kindTitle
    }

    private var azimuths: String? {
        let values = Set((permit.sectors ?? []).map { Azimuth($0.azimuth) })
        guard !values.isEmpty else { return nil }
        return values.sorted().map(\.shortTitle).joined(separator: " / ")
    }

    @ViewBuilder
    private var expiry: some View {
        if let date = APIDate.day(permit.expiresOn) {
            let text = Text(date.formatted(date: .abbreviated, time: .omitted))
            if permit.isExpired {
                HStack(spacing: 4) {
                    text
                    Text("Expired", comment: "A permit whose validity has ended").fontWeight(.semibold)
                }
                .font(.footnote)
                .foregroundStyle(.red)
            } else {
                text
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else {
            Text("No expiry date", comment: "A permit with no expiry date")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
