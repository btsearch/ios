import SwiftUI

struct LayerButton: View {
    let layer: MapSheetLayer
    let conditions: LayerConditions
    let switchLayer: (Bool) -> Void

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiatesWithoutColor
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.mapSheetMetrics) private var metrics
    @ScaledMetric(relativeTo: .largeTitle) private var largestCircle: CGFloat = 54
    @ScaledMetric(relativeTo: .largeTitle) private var badgeSide: CGFloat = 22

    private var circleSide: CGFloat { largestCircle * metrics.circleShare }
    private var isOn: Bool { conditions.switchedOn.contains(layer) }
    private var isAvailable: Bool { conditions.isAvailable(layer) }

    var body: some View {
        TooltipHoldButton(tooltip: layer.summary) {
            switchLayer(!isOn)
        } label: {
            VStack(spacing: metrics.underCircle) {
                circle
                Text(layer.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .opacity(opacity)
            .contentShape(.rect)
        }
        .disabled(!conditions.canSwitch(layer))
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityLabel(layer.title)
        .accessibilityValue(spokenState)
        .accessibilityHint(layer.summary)
        .accessibilityAddTraits(.isToggle)
    }

    private var circle: some View {
        LayerSymbolView(symbol: layer.symbol, size: circleSide * 0.38)
            .foregroundStyle(isOn ? Color(uiColor: .systemBackground) : Color(uiColor: .label))
            .frame(width: circleSide, height: circleSide)
            .background(isOn ? Color.accentColor : Color(uiColor: .secondarySystemFill), in: .circle)
            .overlay(alignment: .bottomTrailing) {
                if let badge {
                    Image(systemName: badge)
                        .font(.system(size: badgeSide * 0.5, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: badgeSide, height: badgeSide)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .circle)
                        .shadow(color: .black.opacity(0.2), radius: 1.5, y: 0.5)
                        .offset(x: badgeSide * 0.2, y: badgeSide * 0.1)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.snappy, value: isOn)
            .animation(.snappy, value: badge)
    }

    private var opacity: Double {
        if isAvailable { return 1 }
        let faded = conditions.canSwitch(layer) ? 0.6 : 0.38
        return contrast == .increased ? faded + 0.2 : faded
    }

    private var badge: String? {
        if conditions.asksToZoomIn(layer) { return "plus.magnifyingglass" }
        return isOn && differentiatesWithoutColor ? "checkmark" : nil
    }

    private var spokenState: String {
        let state = isOn ? String(localized: "On") : String(localized: "Off")
        if !isAvailable { return .commaJoined(state, String(localized: "Not available here")) }
        return .commaJoined(state, conditions.asksToZoomIn(layer) ? String(localized: "Zoom in to see") : nil)
    }
}
