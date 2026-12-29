import SwiftUI

struct MicrowaveLinkDetailView: View {
    let group: MicrowaveLinkGroup
    let close: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @State private var selectedIndex = 0

    private static let shareZoom = 13

    private var direction: MicrowaveLink { group.directions[selectedIndex] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                    .padding(.horizontal, 20)
                if group.directions.count > 1 {
                    directionPicker
                }
                parameters
                side("Transmitting side (TX)", end: direction.tx, isTransmitter: true)
                side("Receiving side (RX)", end: direction.rx, isTransmitter: false)
                permits
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
            .environment(\.cardSurface, .glass)
            .steadyTextColors()
        }
        .navigationTitle(group.licenseeName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: shareURL, subject: Text(shareTitle)) {
                    Label("Share microwave link", systemImage: "square.and.arrow.up")
                }
                Button("Close", systemImage: "xmark", action: close)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            MicrowaveLinkMark(group: group, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    if group.kind != .unknown {
                        Text(group.kind.rawValue)
                            .foregroundStyle(MicrowaveLinkSummary.kindColor(group.kind))
                    }
                    if group.isExpired {
                        Text("Expired")
                            .foregroundStyle(.red)
                    }
                }
                .font(.subheadline.weight(.semibold))
                GapText(meta)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
    }

    private var meta: AttributedString {
        var frequency = LinkFormat.frequency(direction.frequencyMhz)
        if group.kind.countsOtherDirections, group.directions.count > 1 {
            frequency += " +\(group.directions.count - 1)"
        }
        let length = Formatting.preciseDistance(group.length, units: units)
        return .gapJoined([AttributedString(length), AttributedString(frequency), MicrowaveLinkSummary.speeds(group)])
    }

    private var directionPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(group.directions.enumerated()), id: \.element.id) { index, item in
                    FilterChip(chipTitle(item), isOn: index == selectedIndex) {
                        withAnimation(.snappy) { selectedIndex = index }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        // The sheet turns scrolling off at half height, this row still needs it
        .scrollDisabled(false)
    }

    private func chipTitle(_ item: MicrowaveLink) -> String {
        [group.label(for: item), LinkFormat.frequency(item.frequencyMhz), item.polarization].compactMap { $0 }.joined(separator: " ")
    }

    private var parameters: some View {
        CardSection("Link parameters") {
            DetailRow("Frequency", value: "\(LinkFormat.number(direction.frequencyMhz)) MHz (\(LinkFormat.frequency(direction.frequencyMhz)))")
            if let channel = direction.channelNumber {
                DetailRow("Channel number", value: "\(channel)")
            }
            if let width = direction.channelWidthMhz {
                DetailRow("Channel width", value: "\(LinkFormat.number(width)) MHz")
            }
            if let polarization = direction.polarization {
                DetailRow("Polarization", value: polarization)
            }
            if let modulation = direction.modulation {
                DetailRow("Modulation", value: modulation)
            }
            if let speed = MicrowaveLinkGroup.speed(of: direction) {
                DetailRow("Data rate", value: LinkFormat.speed(speed))
            } else if let capacity = direction.capacity {
                DetailRow("Bandwidth", value: LinkFormat.bandwidth(capacity))
            }
        } accessory: {
            if let specsAsOf = direction.specsAsOf {
                Text("As of \(specsAsOf.formatted(date: .abbreviated, time: .omitted))")
            } else {
                Text("No technical data")
                    .foregroundStyle(.orange)
            }
        }
    }

    private func side(_ title: LocalizedStringKey, end: MicrowaveLink.End, isTransmitter: Bool) -> some View {
        CardSection(title) {
            CoordinatesRow(coordinate: end.coordinate)
            if let height = end.groundHeightMeters {
                DetailRow("Ground height", value: Formatting.height(height, units: units, fractionDigits: 0...2))
            }
            if let antenna = end.antenna {
                DetailRow(isTransmitter ? "Antenna type" : "Receiver type", value: antenna.name)
            }
            if let gain = end.antennaGainDbi {
                DetailRow("Antenna gain", value: "\(LinkFormat.number(gain)) dBi")
            }
            if let height = end.antennaHeightMeters {
                DetailRow("Antenna height", value: Formatting.height(height, units: units, fractionDigits: 0...2))
            }
            if isTransmitter, let eirp = end.eirpDbm {
                DetailRow("EIRP", value: "\(LinkFormat.number(eirp)) dBm")
            }
            if isTransmitter, let transmitter = end.transmitter {
                DetailRow("Transmitter type", value: transmitter.name)
            }
            if !isTransmitter, let noise = end.noiseFigureDb {
                DetailRow("Noise figure", value: "\(LinkFormat.number(noise)) dB")
            }
            if let manufacturer = (isTransmitter ? end.transmitter : end.antenna)?.manufacturer?.name {
                DetailRow("Manufacturer", value: manufacturer)
            }
        }
    }

    private var permits: some View {
        CardSection("Permit") {
            ForEach(group.directions) { item in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.permit.number ?? .missingValue)
                            .font(.body.monospaced())
                        GapText(String.gapJoined(item.permit.kind?.title, LinkFormat.frequency(item.frequencyMhz)))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    expiry(item.permit.expiresOn)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private func expiry(_ expiresOn: String?) -> some View {
        if let date = APIDate.day(expiresOn) {
            let text = Text(date.formatted(date: .abbreviated, time: .omitted))
            if APIDate.dayHasPassed(expiresOn) {
                VStack(alignment: .trailing, spacing: 2) {
                    text.foregroundStyle(.red)
                    Text("Expired")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                }
            } else {
                text.foregroundStyle(.secondary)
            }
        } else {
            Text("No expiry date")
                .foregroundStyle(.secondary)
        }
    }

    private var shareURL: URL {
        app.server.mapPage(
            latitude: (group.a.latitude + group.b.latitude) / 2,
            longitude: (group.a.longitude + group.b.longitude) / 2,
            zoom: Self.shareZoom,
            focus: .microwaveLink(group.id)
        )
    }

    private var shareTitle: String {
        .commaJoined(group.licenseeName, Formatting.preciseDistance(group.length, units: units), LinkFormat.frequency(direction.frequencyMhz))
    }
}
