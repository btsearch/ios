import SwiftUI

struct StructureAddressLine: View {
    let address: String?
    let structure: StructureSummary
    let ownerBrand: OperatorBrand?
    let ownerBadgeSize: CGFloat
    var showsPlaceholder = false

    var body: some View {
        if address != nil || !structure.isEmpty {
            SpacedParts {
                if let address {
                    Text(verbatim: address)
                }
                if let type = structure.typeText {
                    typeLabel(type)
                }
                if let owner = structure.owner {
                    HStack(spacing: 5) {
                        if let ownerBrand {
                            OperatorBadge(brand: ownerBrand, size: ownerBadgeSize)
                        }
                        Text(verbatim: owner)
                    }
                }
                if let note = structure.note {
                    Text(verbatim: note)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String.commaJoined(address, structureDescription))
        } else if showsPlaceholder {
            Text("Base station", comment: "Shown in place of a station's address when it has no address or structure details")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func typeLabel(_ text: String) -> some View {
        if let type = structure.type {
            Label(text, systemImage: type.systemImage)
        } else {
            Text(verbatim: text)
        }
    }

    private var structureDescription: String {
        let described: String? = switch (structure.typeText, structure.owner) {
        case let (type?, owner?): String(localized: "\(type), owned by \(owner)", comment: "A structure type and its owner, e.g. Rooftop, owned by Cellnex")
        case let (nil, owner?): String(localized: "Owned by \(owner)")
        case let (type?, nil): type
        case (nil, nil): nil
        }
        return .commaJoined(described, structure.note)
    }
}
