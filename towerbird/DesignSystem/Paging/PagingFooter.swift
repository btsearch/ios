import SwiftUI

struct PagingFooter<Item: Decodable & Identifiable & Sendable, End: View>: View {
    let pager: CursorPager<Item>
    let failure: LocalizedStringKey
    let end: End

    init(_ pager: CursorPager<Item>, failure: LocalizedStringKey, @ViewBuilder end: () -> End) {
        self.pager = pager
        self.failure = failure
        self.end = end()
    }

    var body: some View {
        if pager.cursor != nil, pager.loadMoreFailed {
            VStack(spacing: 6) {
                Text(failure)
                    .foregroundStyle(.secondary)
                Button("Try Again") {
                    Task { await pager.loadMore() }
                }
                .buttonStyle(.borderless)
            }
            .font(.footnote)
            .frame(maxWidth: .infinity)
            .listRowSeparator(.hidden)
        } else if pager.cursor != nil {
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowSeparator(.hidden)
                .task(id: pager.cursor) { await pager.loadMore() }
        } else {
            end
        }
    }
}

extension PagingFooter where End == EmptyView {
    init(_ pager: CursorPager<Item>, failure: LocalizedStringKey) {
        self.init(pager, failure: failure) { EmptyView() }
    }
}
