import CoreLocation
import SwiftUI

struct PlaceSheet<Subtitle: View, Actions: View, Content: View>: View {
    let heading: PlaceHeading?
    let coordinate: CLLocationCoordinate2D?
    let isLoading: Bool
    let close: () -> Void
    let fitHeight: (CGFloat) -> Void
    var isApproximate = false
    var titleNote: PlaceTitleNote?
    @ViewBuilder let subtitle: () -> Subtitle
    @ViewBuilder let actions: (CLLocationCoordinate2D) -> Actions
    @ViewBuilder let content: () -> Content

    @Environment(\.coordinateFormat) private var coordinateFormat
    @State private var isScrolled = false
    @State private var headerHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            // Outside the scroll view, so dragging the header always moves the sheet
            VStack(spacing: 0) {
                SheetTitleBar(title: { titleBlock }, close: close)
                Divider()
                    .opacity(isScrolled ? 1 : 0)
                    .animation(.easeOut(duration: 0.15), value: isScrolled)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            scrollContent
        }
        .steadyTextColors()
        .fitsSheet(isLoading ? nil : headerHeight + contentHeight, fitHeight: fitHeight)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            Group {
                titleLine
                subtitle()
            }
            // Animating the wider layout would cross-fade the text
            .transaction { $0.animation = nil }
            if let coordinate {
                PlaceCoordinatesLine(coordinate: coordinate, isApproximate: isApproximate)
                    .padding(.top, 3)
            }
        }
    }

    @ViewBuilder
    private var titleLine: some View {
        if let titleNote {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                title
                PlaceTitleNoteText(note: titleNote)
            }
        } else {
            title
        }
    }

    @ViewBuilder
    private var title: some View {
        if let heading {
            heading.titleText(font: .title2.bold(), regionFont: .body)
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
        } else if let coordinate {
            Text(verbatim: coordinateFormat.format(coordinate))
                .font(.title2.bold())
                .monospacedDigit()
                .lineLimit(2)
                .accessibilityAddTraits(.isHeader)
        } else {
            Text("Location")
                .font(.title2.bold())
                .redacted(reason: .placeholder)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let coordinate {
                    actions(coordinate)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 20)
                }
                content()
            }
            .padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 0.5
        } action: { _, scrolled in
            isScrolled = scrolled
        }
    }
}

struct PlaceTitleNote {
    let text: String
    let hint: String
}

struct PlaceTitleNoteText: View {
    let note: PlaceTitleNote

    var body: some View {
        Text(verbatim: note.text)
            .font(.body)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .fixedSize()
            .tooltip(note.hint)
    }
}

struct PlaceSheetRows<Value, Rows: View>: View {
    let state: LoadState<Value>
    let retry: () async -> Void
    @ViewBuilder let rows: (Value) -> Rows

    var body: some View {
        switch state {
        case let .loaded(value):
            rows(value)
        case let .failed(message):
            SheetLoadFailure(message: message, retry: retry)
                .padding(.horizontal, 20)
        case .loading:
            PlaceSheetProgress()
        }
    }
}
