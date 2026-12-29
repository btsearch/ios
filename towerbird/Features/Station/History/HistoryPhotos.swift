import SwiftUI

struct HistoryPhotos: View {
    let changes: [HistoryChange]

    @State private var openedPhoto: Int?

    private static let thumbSize: CGFloat = 64

    private enum Piece {
        case photo(HistoryChange.PhotoRef, isFaded: Bool)
        case arrow

        var viewableRef: HistoryChange.PhotoRef? {
            guard case let .photo(ref, _) = self, ref.urls != nil else { return nil }
            return ref
        }
    }

    static func hasPhotos(in changes: [HistoryChange]) -> Bool {
        !pieces(in: changes).isEmpty
    }

    private static func pieces(in changes: [HistoryChange]) -> [Piece] {
        var pieces: [Piece] = []
        for change in changes {
            pieces += (change.added ?? []).map { Piece.photo($0, isFaded: false) }
            pieces += (change.removed ?? []).map { Piece.photo($0, isFaded: true) }
        }
        if let main = changes.lazy.compactMap(\.main).first {
            if let from = main.from { pieces.append(.photo(from, isFaded: true)) }
            if main.from != nil, main.to != nil { pieces.append(.arrow) }
            if let to = main.to { pieces.append(.photo(to, isFaded: false)) }
        }
        return pieces
    }

    var body: some View {
        let pieces = Self.pieces(in: changes)
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(Array(pieces.enumerated()), id: \.offset) { index, piece in
                    switch piece {
                    case .arrow:
                        Image(systemName: "arrow.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    case let .photo(ref, isFaded):
                        thumb(ref, viewerIndex: viewerIndex(of: index, in: pieces))
                            .opacity(isFaded ? 0.4 : 1)
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
        .photoViewer(index: $openedPhoto) {
            pieces.compactMap(\.viewableRef).enumerated().map { offset, ref in Self.viewerItem(ref, offset: offset) }
        }
    }

    @ViewBuilder
    private func thumb(_ ref: HistoryChange.PhotoRef, viewerIndex: Int?) -> some View {
        let image = RemoteImage(url: ref.urls?.thumb.url, pointSize: Self.thumbSize)
            .frame(width: Self.thumbSize, height: Self.thumbSize)
            .clipShape(.rect(cornerRadius: 10, style: .continuous))
        if let viewerIndex {
            Button { openedPhoto = viewerIndex } label: { image }
                .buttonStyle(.plain)
                .accessibilityLabel("Photo")
        } else {
            image
                .accessibilityLabel("Photo unavailable")
        }
    }

    private func viewerIndex(of pieceIndex: Int, in pieces: [Piece]) -> Int? {
        guard pieces[pieceIndex].viewableRef != nil else { return nil }
        return pieces[..<pieceIndex].count(where: { $0.viewableRef != nil })
    }

    private static func viewerItem(_ ref: HistoryChange.PhotoRef, offset: Int) -> PhotoViewer.Item {
        PhotoViewer.Item(
            id: ref.id ?? "history-\(offset)",
            url: ref.urls?.display.url,
            fullURL: ref.urls?.full?.url
        )
    }
}
