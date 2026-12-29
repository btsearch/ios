import SwiftUI

struct StationIdentityHeader: View {
    let identity: StationIdentity
    var virtualBadge: VirtualStationBadge?
    let source: Binding<StationSource>?
    let registerName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StationIdentityName(identity: identity) {
                if let virtualBadge {
                    virtualBadge
                        .fixedSize()
                }
                if identity.city == nil, let status = identity.status {
                    StationStatusBadge(label: status)
                }
            }
            if hasPlaceLine {
                placeLine
                    .padding(.top, 12)
            }
            StructureAddressLine(address: identity.address, structure: identity.structure, ownerBrand: identity.ownerBrand, ownerBadgeSize: 16, showsPlaceholder: identity.showsAddressPlaceholder)
                .padding(.top, hasPlaceLine ? 4 : 8)
            StationDatesLine(createdAt: identity.createdAt, updatedAt: identity.updatedAt)
        }
    }

    private var hasPlaceLine: Bool { identity.city != nil || source != nil }

    private var placeLine: some View {
        HStack(spacing: 12) {
            if let city = identity.city {
                PlaceStatusText(place: Text(verbatim: city).font(.title2.weight(.semibold)).foregroundStyle(.primary), status: identity.status)
            }
            Spacer(minLength: 0)
            if let source {
                StationSourcePicker(selection: source, registerName: registerName)
            }
        }
    }
}

struct StationDatesLine: View {
    let createdAt: Date?
    let updatedAt: Date?

    var body: some View {
        if createdAt != nil || updatedAt != nil {
            SpacedParts {
                created
                updated
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private var created: some View {
        if let createdAt {
            Text("Created \(Formatting.relative(createdAt))", comment: "How long ago a station was added, such as Created 2 years ago")
                .lineLimit(1)
                .tooltip(Formatting.fullDateTime(createdAt))
        }
    }

    @ViewBuilder
    private var updated: some View {
        if let updatedAt {
            Text("Updated \(Formatting.relative(updatedAt))", comment: "When a station or cell last changed, such as Updated yesterday")
                .lineLimit(1)
                .tooltip(Formatting.fullDateTime(updatedAt))
        }
    }
}
