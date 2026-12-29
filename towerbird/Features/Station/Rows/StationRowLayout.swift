import SwiftUI

struct StationRowLayout<Tags: View, Lines: View, Trailing: View>: View {
    let brand: OperatorBrand
    let badgeSize: CGFloat
    let title: StationTitle
    var networkCode: String?
    var sortValue: String?
    var technologies: AttributedString?
    @ViewBuilder let tags: () -> Tags
    @ViewBuilder let lines: () -> Lines
    @ViewBuilder let trailing: () -> Trailing

    @Environment(\.isListColumn) private var isListColumn

    var body: some View {
        HStack(spacing: 12) {
            OperatorBadge(brand: brand, size: badgeSize)
            VStack(alignment: .leading, spacing: 2) {
                if let sortValue, isListColumn {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                heading
                                // Only the name decides whether the value fits beside it
                                details
                                    .frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                            }
                            sortText(sortValue)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            heading
                            HStack(spacing: 8) {
                                code
                                Spacer(minLength: 0)
                                sortText(sortValue)
                            }
                            lines()
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            heading
                            details
                        }
                        if let sortValue {
                            Spacer(minLength: 0)
                            sortText(sortValue)
                        }
                    }
                }
                if let technologies {
                    Text(technologies)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .accessibilityElement(children: .combine)
    }

    private var heading: some View {
        HStack(spacing: 6) {
            title
                .font(.body)
                .foregroundStyle(.primary)
            tags()
        }
    }

    @ViewBuilder
    private var code: some View {
        if let networkCode {
            NetworkCodeText(code: networkCode)
        }
    }

    @ViewBuilder
    private var details: some View {
        code
        lines()
    }

    private func sortText(_ value: String) -> some View {
        Text(verbatim: value)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .fixedSize()
    }
}
