import SwiftUI

struct MapQueryToken: View {
    let query: String
    let edit: () -> Void
    let clear: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: edit) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    Text(query)
                        .lineLimit(1)
                }
                .padding(.leading, 14)
                .padding(.trailing, 4)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .accessibilityLabel("Map search, \(query)")
            .accessibilityHint("Edits the search.")

            TokenClearButton(action: clear)
                .accessibilityLabel("Clear map search")
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .glassBackground(in: .capsule, interactive: true)
    }
}

struct MapListToken: View {
    let name: String
    let close: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "list.star")
                    .foregroundStyle(Color.accentColor)
                Text(name)
                    .fontWeight(.semibold)
                    .lineLimit(1)
            }
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .frame(minHeight: 44)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Showing list \(name)")

            TokenClearButton(action: close)
                .buttonStyle(.plain)
                .accessibilityLabel("Show the whole map")
        }
        .font(.subheadline)
        .foregroundStyle(Color.primary)
        .glassBackground(in: .capsule)
    }
}

private struct TokenClearButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.secondary)
                .padding(.leading, 4)
                .padding(.trailing, 12)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
    }
}
