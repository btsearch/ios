import SwiftUI

enum PlaceRowLayout {
    static let badgeSize: CGFloat = 40
    static let dividerInset: CGFloat = 16 + badgeSize + 12
}

struct PlaceRow<Tags: View, Lines: View>: View {
    let brand: OperatorBrand
    let name: String
    let siteID: String?
    let networkCode: String?
    let networks: [SharedNetwork]
    let tags: Tags
    let lines: Lines

    init(
        brand: OperatorBrand,
        name: String,
        siteID: String?,
        networkCode: String? = nil,
        networks: [SharedNetwork] = [],
        @ViewBuilder tags: () -> Tags,
        @ViewBuilder lines: () -> Lines
    ) {
        self.brand = brand
        self.name = name
        self.siteID = siteID
        self.networkCode = networkCode
        self.networks = networks
        self.tags = tags()
        self.lines = lines()
    }

    var body: some View {
        StationRowLayout(brand: brand, badgeSize: PlaceRowLayout.badgeSize, title: StationTitle(operatorName: name, siteID: siteID, networks: networks), networkCode: networkCode) {
            tags
        } lines: {
            lines
        } trailing: {
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }
}

struct PlaceRowsCard<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let open: (Item) -> Void
    let row: (Item) -> Row

    init(items: [Item], open: @escaping (Item) -> Void, @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.open = open
        self.row = row
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                Button { open(item) } label: {
                    row(item)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .contentShape(.rect)
                }
                .buttonStyle(.cardRow)
                .accessibilityHint("Opens the station.")
                if item.id != items.last?.id {
                    Divider().padding(.leading, PlaceRowLayout.dividerInset)
                }
            }
        }
        .padding(.vertical, 4)
        .clipShape(.card)
        .glassBackground(in: .card)
        .padding(.horizontal, 16)
    }
}
