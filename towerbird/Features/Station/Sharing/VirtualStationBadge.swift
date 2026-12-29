import SwiftUI

struct VirtualStationBadge: View {
    struct Host {
        let title: String
        let brand: OperatorBrand
    }

    let countryCode: String?
    let host: Host?
    let openHost: () -> Void

    @State private var isPresented = false

    static let foreground = Color.dynamic(light: 0x92400E, dark: 0xFCD34D)
    static let fill = Color.dynamic(light: 0xFBE3A6, dark: 0x45381A)

    var body: some View {
        Button { isPresented = true } label: {
            HStack(spacing: 3) {
                Image(systemName: "link")
                    .font(.caption2.weight(.bold))
                Text("Virtual")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(Self.foreground)
            .padding(.horizontal, 7)
            .frame(height: 20)
            .background(Self.fill, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Virtual Station")
        .accessibilityHint("Shows the station whose hardware it runs on.")
        .popover(isPresented: $isPresented) {
            card
                .presentationCompactAdaptation(.popover)
        }
    }

    private var card: some View {
        let term = String(localized: "RAN sharing", comment: "Inserted into \"Runs on the hardware of the station below through %@\"")
        let explanation = String(localized: "Runs on the hardware of the station below through \(term).")
        return VStack(alignment: .leading, spacing: 8) {
            Text("Virtual Station")
                .font(.headline)
            Text(SharingLinks.linking(term, in: explanation, to: SharingLinks.ranSharing(countryCode: countryCode)))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                isPresented = false
                openHost()
            } label: {
                hostRow
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .sharingCardLayout()
    }

    private var hostRow: some View {
        HStack(spacing: 10) {
            if let host {
                OperatorBadge(brand: host.brand, size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: host.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Host station")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Open Host Station")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 12, style: .continuous))
        .contentShape(.rect)
    }
}

extension VirtualStationBadge {
    @MainActor
    init?(_ station: Station, among stations: [Station], catalog: Catalog, openHost: @escaping (_ hostID: Int) -> Void) {
        guard let hostID = station.hostStationId else { return nil }
        let host = stations.first { $0.id == hostID }.map { Host(title: catalog.title(for: $0), brand: catalog.brand(forOperatorID: $0.operatorId)) }
        self.init(countryCode: catalog.countryCode(of: station), host: host) { openHost(hostID) }
    }
}
