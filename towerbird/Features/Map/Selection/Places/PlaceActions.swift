import CoreLocation
import SwiftUI

struct PlaceActions<Extra: View>: View {
    enum Share {
        case hidden
        case pending
        case link(URL, subject: Text? = nil)
    }

    let coordinate: CLLocationCoordinate2D
    let share: Share
    var titleLines = 1
    var offersDirections = true
    @ViewBuilder let extra: () -> Extra

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.isBesideMap) private var isBesideMap

    var body: some View {
        if titleLines > 1, !dynamicTypeSize.fitsActionTiles, !dynamicTypeSize.stacksPlaceActions(besideMap: isBesideMap) {
            ScrollView(.horizontal) {
                tiles
                    .labelStyle(PlaceActionLabelStyle())
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        } else {
            tiles
                .labelStyle(PlaceActionLabelStyle(reservedLines: titleLines))
        }
    }

    private var tiles: some View {
        PlaceActionStack {
            if offersDirections {
                DirectionsButton(coordinate: coordinate, style: .fullWidth)
                    .buttonStyle(PlaceActionButtonStyle(isProminent: true))
            }
            Group {
                switch share {
                case .hidden:
                    EmptyView()
                case .pending:
                    Button("Share", systemImage: "square.and.arrow.up") {}
                        .disabled(true)
                case let .link(url, subject):
                    ShareLink(item: url, subject: subject) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
                extra()
            }
            .buttonStyle(PlaceActionButtonStyle(isProminent: false))
        }
    }
}

struct PlaceActionStack<Content: View>: View {
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.isBesideMap) private var isBesideMap

    var body: some View {
        if dynamicTypeSize.stacksPlaceActions(besideMap: isBesideMap) {
            VStack(spacing: 8) { content }
                .environment(\.isPlaceActionRow, true)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            HStack(spacing: 8) { content }
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private extension EnvironmentValues {
    @Entry var isPlaceActionRow = false
}

extension PlaceActions where Extra == EmptyView {
    init(coordinate: CLLocationCoordinate2D, share: Share) {
        self.init(coordinate: coordinate, share: share) { EmptyView() }
    }
}

extension PlaceActions.Share {
    init(_ url: URL?) {
        self = url.map { .link($0) } ?? .pending
    }
}

extension DynamicTypeSize {
    var fitsActionTiles: Bool { self <= .xLarge }

    fileprivate func stacksPlaceActions(besideMap isBesideMap: Bool) -> Bool { isBesideMap && isAccessibilitySize }
}

struct PlaceActionLabelStyle: LabelStyle {
    var titleLines = 1
    var reservedLines = 1

    @Environment(\.isPlaceActionRow) private var isRow

    func makeBody(configuration: Configuration) -> some View {
        if isRow {
            HStack(spacing: 14) {
                configuration.icon
                    .font(.title3)
                configuration.title
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
        } else {
            tile(configuration)
        }
    }

    private func tile(_ configuration: Configuration) -> some View {
        VStack(spacing: 4) {
            configuration.icon
                .font(.title3)
                .frame(maxHeight: .infinity)
            ZStack(alignment: .top) {
                if reservedLines > 1 {
                    Text(verbatim: " ")
                        .lineLimit(reservedLines, reservesSpace: true)
                        .hidden()
                }
                configuration.title
                    .lineLimit(titleLines)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: titleLines > 1)
            }
            .font(.footnote.weight(.semibold))
        }
    }
}

struct PlaceActionButtonStyle: ButtonStyle {
    let isProminent: Bool
    var isSelected = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isPlaceActionRow) private var isRow

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return configuration.label
            .foregroundStyle(isProminent ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
            .padding(.horizontal, isRow ? 16 : 8)
            .padding(.vertical, isRow ? 14 : 9)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(background, in: shape)
            .contentShape(shape)
            .opacity(opacity(isPressed: configuration.isPressed))
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }

    private var background: AnyShapeStyle {
        if isProminent { return AnyShapeStyle(.tint) }
        return isSelected ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(Color(uiColor: .tertiarySystemFill))
    }

    private func opacity(isPressed: Bool) -> Double {
        if isPressed { return 0.6 }
        return isEnabled ? 1 : 0.4
    }
}
