import SwiftUI

extension EnvironmentValues {
    @Entry var hasTightRows = false
}

private struct GroupTitle: View {
    let text: Text
    var trailing: String?

    var body: some View {
        HStack {
            text
            Spacer()
            if let trailing { Text(trailing).monospacedDigit() }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
    }
}

struct ResultGroup<Content: View>: View {
    let title: Text?
    let trailing: String?
    let footer: Text?
    let dividerInset: CGFloat
    let content: Content

    @Environment(\.hasTightRows) private var hasTightRows

    init(_ title: LocalizedStringKey, trailing: String? = nil, footer: Text? = nil, dividerInset: CGFloat = 60, @ViewBuilder content: () -> Content) {
        self.init(title: Text(title), trailing: trailing, footer: footer, dividerInset: dividerInset, content: content)
    }

    init(title: Text? = nil, trailing: String? = nil, footer: Text? = nil, dividerInset: CGFloat = 60, @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing
        self.footer = footer
        self.dividerInset = dividerInset
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let title, !hasTightRows {
                GroupTitle(text: title, trailing: trailing)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows) { row in
                        row
                            .padding(.horizontal, 16)
                            .padding(.vertical, hasTightRows ? 2 : 8)
                        if row.id != rows.last?.id {
                            Divider().padding(.leading, dividerInset)
                        }
                    }
                }
            }
            if let footer {
                footer
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
            }
        }
    }
}

struct ResultIcon<Symbol: View>: View {
    let color: Color
    @ViewBuilder let symbol: Symbol

    var body: some View {
        symbol
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(color.gradient, in: .circle)
            .accessibilityHidden(true)
    }
}

extension ResultIcon where Symbol == Image {
    init(systemImage: String, color: Color) {
        self.init(color: color) { Image(systemName: systemImage) }
    }
}
