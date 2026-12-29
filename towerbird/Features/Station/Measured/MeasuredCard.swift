import SwiftUI

struct MeasuredCard<Header: View, Rows: View>: View {
    @ViewBuilder let rows: () -> Rows
    @ViewBuilder let header: () -> Header

    @Environment(\.cardSurface) private var surface

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header()
            Group(subviews: rows()) { rows in
                ForEach(rows) { row in
                    row
                        .padding(.horizontal, 16)
                    if row.id != rows.last?.id {
                        Divider().padding(.leading, 16)
                    }
                }
            }
        }
        .modifier(CardBackground(surface: surface))
        .padding(.horizontal, 16)
    }
}

extension MeasuredCard where Header == EmptyView {
    init(@ViewBuilder rows: @escaping () -> Rows) {
        self.init(rows: rows) { EmptyView() }
    }
}

struct MeasuredCardTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
    }
}

struct MeasuredValueRow: View {
    let label: Text
    let value: String
    var difference: String?
    var hint: String?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    beside
                    stacked
                }
            }
        }
        .monospacedDigit()
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .tooltip(hint)
    }

    private var beside: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            label
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 1) {
                Text(verbatim: value)
                    .foregroundStyle(.secondary)
                differenceText
            }
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 2) {
            label
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(verbatim: value)
            differenceText
        }
    }

    @ViewBuilder
    private var differenceText: some View {
        if let difference {
            Text(verbatim: difference)
                .font(.subheadline)
                .foregroundStyle(Color.caution)
        }
    }
}

struct MeasuredSignalHeader<Title: View, Chart: View>: View {
    @ViewBuilder let title: () -> Title
    @ViewBuilder let chart: () -> Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            title()
                .frame(minHeight: 32)
            chart()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .endsRestingSheet()
    }
}
