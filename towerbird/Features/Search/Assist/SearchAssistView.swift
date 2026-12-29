import SwiftUI

struct SearchAssistView: View {
    let model: SearchFieldModel
    let assist: SearchAssist

    var body: some View {
        switch assist {
        case let .home(keywords):
            SearchHomeView(model: model, keywords: keywords)
        case let .allFilters(keywords):
            SearchAllFiltersView(model: model, keywords: keywords)
        case .keywords:
            EmptyView()
        case let .values(values):
            SearchValuesView(model: model, values: values)
        }
    }
}

struct SearchKeywordsSection: View {
    let keywords: [SearchKeyword]
    let choose: (SearchKeyword) -> Void

    var body: some View {
        ResultGroup("Filters", dividerInset: 16) {
            ForEach(keywords) { keyword in
                Button { choose(keyword) } label: {
                    SearchKeywordRow(keyword: keyword)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct SearchKeywordRow: View {
    let keyword: SearchKeyword

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: keyword.key)
                .font(.body.weight(.semibold))
                .monospaced()
                .foregroundStyle(Color.accentColor)
            Text(keyword.summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
}

private struct SearchPageHeader: View {
    let title: Text
    var trailing: String?
    let back: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            SearchBackButton(action: back)
            title
                .font(.headline)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            if let trailing {
                Text(verbatim: trailing)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
    }
}

struct SearchBackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 32, height: 32)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back")
    }
}

private struct SearchHomeView: View {
    let model: SearchFieldModel
    let keywords: [SearchKeyword]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if model.isAddingFilter {
                SearchPageHeader(title: Text("Add Filter"), back: { model.goBack() })
            }
            ResultGroup("Filters", dividerInset: 16) {
                ForEach(keywords) { keyword in
                    Button { model.choose(keyword) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            SearchKeywordRow(keyword: keyword)
                            if let example = keyword.example {
                                Text("Example: \(Text(verbatim: example).monospaced())")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(.rect)
                    }
                }
                Button { model.showAllFilters() } label: {
                    HStack(spacing: 8) {
                        Text("All Filters")
                            .foregroundStyle(.primary)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
            }
            .buttonStyle(.plain)
            SearchRecentsSection(model: model)
        }
    }
}

private struct SearchAllFiltersView: View {
    let model: SearchFieldModel
    let keywords: [SearchKeyword]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SearchPageHeader(title: Text("All Filters"), trailing: keywords.count.formatted(), back: { model.goBack() })
            ForEach(SearchKeyword.Category.allCases, id: \.self) { category in
                let listed = keywords.filter { $0.category == category }
                if !listed.isEmpty {
                    ResultGroup(title: Text(category.title), dividerInset: 16) {
                        ForEach(listed) { keyword in
                            Button { model.choose(keyword) } label: {
                                SearchKeywordRow(keyword: keyword)
                            }
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }
}
