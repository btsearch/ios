import SwiftUI

private struct SharedNetworkMarks: View {
    let networks: [SharedNetwork]
    let size: CGFloat

    private static let gapWidth: CGFloat = 1.5

    private var spacing: CGFloat { 2 * Self.gapWidth - size * 0.3 }
    private var gapSize: CGFloat { size + 2 * Self.gapWidth }

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(networks) { network in
                OperatorBadge(brand: network.brand, size: size)
                    .mask { gapMask(cutsGap: network != networks.last) }
            }
        }
    }

    private func gapMask(cutsGap: Bool) -> some View {
        Rectangle()
            .overlay(alignment: .leading) {
                if cutsGap {
                    RoundedRectangle(cornerRadius: gapSize * 0.32, style: .continuous)
                        .frame(width: gapSize, height: gapSize)
                        .offset(x: size + spacing - Self.gapWidth)
                        .blendMode(.destinationOut)
                }
            }
            .compositingGroup()
    }
}

struct SharedNetworksButton: View {
    let networks: [SharedNetwork]
    let title: String
    let hint: String
    var size: CGFloat = 16
    var showsNames = false
    var spokenPrefix: String? = SharedNetworksButton.sharedWith

    @State private var isPresented = false

    var body: some View {
        Button { isPresented = true } label: {
            Group {
                if showsNames {
                    namesLine
                } else {
                    SharedNetworkMarks(networks: networks, size: size)
                }
            }
            .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: spokenLabel))
        .popover(isPresented: $isPresented) {
            card
                .presentationCompactAdaptation(.popover)
        }
    }

    private var spokenLabel: String {
        let names = networks.map(\.displayName).formatted(.list(type: .and))
        return spokenPrefix.map { "\($0): \(names)" } ?? names
    }

    private var namesLine: some View {
        FlowLayout(spacing: 8, lineSpacing: 4) {
            Text(verbatim: Self.sharedWith)
                .font(.footnote)
                .foregroundStyle(.secondary)
            ForEach(networks) { network in
                HStack(spacing: 5) {
                    OperatorBadge(brand: network.brand, size: size)
                    Text(verbatim: network.displayName)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: title)
                .font(.headline)
            Text(SharingLinks.linking("MOCN", in: hint, to: SharingLinks.mocn))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(networks) { network in
                    HStack(spacing: 10) {
                        OperatorBadge(brand: network.brand, size: 22)
                        Text(verbatim: network.displayName)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.top, 2)
        }
        .lineLimit(nil)
        .sharingCardLayout()
    }
}

extension SharedNetworksButton {
    static var sharedWith: String {
        String(localized: "Shared with", comment: "Before the networks a station also broadcasts for")
    }

    static func station(_ networks: [SharedNetwork], showsNames: Bool = true) -> SharedNetworksButton {
        SharedNetworksButton(
            networks: networks,
            title: String(localized: "Station Shared with Other Networks"),
            hint: String(localized: "At least one cell of this station also broadcasts for the networks below. Their phones use it as their own network's cell through \("MOCN").", comment: "%@ is MOCN, linked to an explainer"),
            showsNames: showsNames
        )
    }

    static func cell(_ networks: [SharedNetwork]) -> SharedNetworksButton {
        SharedNetworksButton(
            networks: networks,
            title: String(localized: "Cell Shared with Other Networks"),
            hint: String(localized: "Besides the station's operator, this cell also broadcasts for the networks below. Their phones use it as their own network's cell through \("MOCN").", comment: "%@ is MOCN, linked to an explainer"),
            size: 14
        )
    }

    static func technology(_ networks: [SharedNetwork], rat: String) -> SharedNetworksButton {
        SharedNetworksButton(
            networks: networks,
            title: String(localized: "Cells Shared with Other Networks"),
            hint: String(localized: "Besides the station's operator, every \(rat) cell of this station also broadcasts for the networks below. Their phones use these cells as their own network's cells through \("MOCN").", comment: "The first %@ is a technology like LTE, the second is MOCN, linked to an explainer"),
            spokenPrefix: nil
        )
    }
}
