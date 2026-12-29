import SwiftUI

struct SearchRecentsSection: View {
    let model: SearchFieldModel

    var body: some View {
        if !model.recents.isEmpty {
            ResultGroup("Recent Searches") {
                ForEach(model.recents, id: \.self) { query in
                    let parsed = SearchQuery.parse(query)
                    HStack(spacing: 12) {
                        Button { model.apply(query) } label: {
                            HStack(spacing: 12) {
                                ResultIcon(systemImage: "clock.arrow.circlepath", color: .gray)
                                HStack(spacing: 6) {
                                    ForEach(parsed.tokens) { token in
                                        SearchTokenCapsule(token: token)
                                    }
                                    if !parsed.text.isEmpty {
                                        Text(verbatim: parsed.text)
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(.rect)
                        }
                        Button("Remove from Recent Searches", systemImage: "xmark") { model.forget(query) }
                            .labelStyle(.iconOnly)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
