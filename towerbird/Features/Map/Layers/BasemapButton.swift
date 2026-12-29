import SwiftUI

struct BasemapButton: View {
    let style: AppSettings.MapStyle
    let preview: UIImage?
    let isSelected: Bool
    let select: () -> Void

    @Environment(\.mapSheetMetrics) private var metrics

    static let pictureSide: CGFloat = 64

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Button(action: select) {
            VStack(spacing: 4) {
                Color(uiColor: .tertiarySystemFill)
                    .frame(width: metrics.pictureSide, height: metrics.pictureSide)
                    .overlay {
                        if let preview {
                            Image(uiImage: preview)
                                .resizable()
                                .scaledToFill()
                                .transition(.opacity)
                        }
                    }
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5) }
                    .padding(3)
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(Color.accentColor, lineWidth: 2.5)
                        }
                    }
                Text(style.shortTitle)
                    .font(.caption)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
            .animation(.easeOut(duration: 0.2), value: preview != nil)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private extension AppSettings.MapStyle {
    var shortTitle: String {
        switch self {
        case .openStreetMap: "OSM"
        case .openTopoMap: "Topo"
        case .standard, .soft, .openFreeMap, .satellite: title
        }
    }
}
