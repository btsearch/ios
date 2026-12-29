import SwiftUI

struct StationIdentityName<Trailing: View>: View {
    let identity: StationIdentity
    var wrapsTrailing = false
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StationIdentityLabel(
                brand: identity.brand,
                operatorName: identity.operatorName,
                networkCode: identity.networkCode,
                displayID: identity.displayID,
                isConfirmed: identity.isConfirmed,
                size: .header,
                wrapsTrailing: wrapsTrailing,
                trailing: trailing
            )
            if !identity.networks.isEmpty {
                SharedNetworksButton.station(identity.networks)
                    .padding(.top, 10)
            }
        }
    }
}

struct StationIdentityLabel<Trailing: View>: View {
    enum Size {
        case header, card
    }

    let brand: OperatorBrand
    let operatorName: String
    let networkCode: String?
    let displayID: String?
    let isConfirmed: Bool
    let size: Size
    var wrapsTrailing = false
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: size == .header ? .bottom : .center, spacing: size == .header ? 14 : 12) {
            OperatorBadge(brand: brand, size: size == .header ? 60 : 44, reportsLogoTop: size == .header)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: operatorName)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if size == .header, let networkCode {
                        NetworkCodeText(code: networkCode)
                            .layoutPriority(1)
                    }
                }
                idLine
                    .alignmentGuide(.stationIDLine) { $0[VerticalAlignment.center] }
                if size == .card, let networkCode {
                    NetworkCodeText(code: networkCode)
                }
            }
            if size == .header {
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private var idLine: some View {
        if wrapsTrailing {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    number
                    trailing()
                }
                VStack(alignment: .leading, spacing: 0) {
                    number
                    trailing()
                }
            }
        } else {
            HStack(spacing: size == .header ? 7 : 6) {
                number
                if isConfirmed {
                    ConfirmedSeal()
                        .font(size == .header ? .title3 : nil)
                }
                trailing()
            }
        }
    }

    @ViewBuilder
    private var number: some View {
        if let displayID {
            Text(verbatim: displayID)
                .font(size == .header ? .largeTitle.weight(.heavy) : .title2.bold())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(size == .header ? 0.6 : 0.7)
        }
    }
}

extension StationIdentityLabel where Trailing == EmptyView {
    init(brand: OperatorBrand, operatorName: String, networkCode: String?, displayID: String?, isConfirmed: Bool, size: Size) {
        self.init(brand: brand, operatorName: operatorName, networkCode: networkCode, displayID: displayID, isConfirmed: isConfirmed, size: size) { EmptyView() }
    }
}

extension VerticalAlignment {
    private enum StationIDLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    static let stationIDLine = VerticalAlignment(StationIDLine.self)
}
