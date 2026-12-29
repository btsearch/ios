import CoreLocation
import SwiftUI

struct MeasureCrosshair: View {
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color(uiColor: MeasureStyle.color), lineWidth: 2)
                .background(Circle().fill(.white.opacity(0.35)))
                .frame(width: 26, height: 26)
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color(uiColor: MeasureStyle.color))
        }
        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
        .accessibilityHidden(true)
    }
}

struct MeasureReadout: View {
    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @Environment(\.coordinateFormat) private var coordinateFormat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsDetails = false
    @State private var copies = 0

    var body: some View {
        let measure = app.mapStore.measure
        let reading = measure.currentReading

        GlassGroup {
            VStack(alignment: .leading, spacing: 0) {
                if showsDetails {
                    VStack(alignment: .leading, spacing: 12) {
                        details(reading, measure: measure)
                        Divider()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .transition(.blurReplace)
                }
                HStack(spacing: 4) {
                    readingButton(reading, isActive: measure.isActive)
                    if showsDetails {
                        Spacer(minLength: 0)
                    }
                    if measure.isActive {
                        measuringControls(measure, canSave: reading != nil)
                    } else {
                        Button(role: .destructive) {
                            withAnimation(.snappy) { measure.clearSaved() }
                        } label: {
                            toolbarIcon("Clear Saved Measurements", systemImage: "trash")
                        }
                    }
                }
                .font(.body.weight(.medium))
                .buttonStyle(.plain)
                .padding(4)
            }
            .frame(maxWidth: showsDetails ? 440 : nil)
            .glassBackground(in: .rect(cornerRadius: 26, style: .continuous), interactive: true)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .sensoryFeedback(.success, trigger: measure.saved.count) { old, new in new > old }
        .sensoryFeedback(.success, trigger: copies)
        .onChange(of: measure.isActive) { showsDetails = false }
    }

    private var valueLineLimit: Int? { dynamicTypeSize.isAccessibilitySize ? nil : 1 }

    private func readingButton(_ reading: MeasureReading?, isActive: Bool) -> some View {
        Button {
            let shows = !showsDetails
            withAnimation(.snappy) { showsDetails = shows }
            let state = shows
                ? String(localized: "Expanded", comment: "VoiceOver announcement after the measurement details open")
                : String(localized: "Collapsed", comment: "VoiceOver announcement after the measurement details close")
            AccessibilityNotification.Announcement(state).post()
        } label: {
            HStack(spacing: 8) {
                readingLines(reading, isActive: isActive)
                Image(systemName: "chevron.up")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(showsDetails ? 180 : 0))
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .accessibilityLabel(isActive ? Text("Distance") : Text("Last saved"))
        .accessibilityValue(reading?.spokenText(units: units) ?? "")
        .accessibilityHint(showsDetails ? Text("Hides details.") : Text("Shows details."))
        .accessibilityAddTraits(isActive ? .updatesFrequently : [])
    }

    @ViewBuilder
    private func readingLines(_ reading: MeasureReading?, isActive: Bool) -> some View {
        let lines = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        let distance = Text(reading?.distanceText(units: units) ?? .missingValue)
            .font(.headline)
            .contentTransition(.numericText())
        let azimuth = Text(reading?.azimuthText ?? .missingValue)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
        lines {
            if isActive {
                distance
                azimuth
            } else {
                Text("Last saved")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    distance
                    azimuth
                }
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    @ViewBuilder
    private func measuringControls(_ measure: MeasureSession, canSave: Bool) -> some View {
        Button {
            measure.showsCircle.toggle()
        } label: {
            toolbarIcon("Coverage circle", systemImage: measure.showsCircle ? "circle.circle.fill" : "circle.dashed")
                .foregroundStyle(measure.showsCircle ? Color(uiColor: MeasureStyle.color) : Color.primary)
                .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityValue(measure.showsCircle ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)

        Button {
            withAnimation(.snappy) { measure.save() }
        } label: {
            Label("Save", systemImage: "checkmark")
                .labelStyle(.iconOnly)
        }
        .buttonBorderShape(.circle)
        .glassProminentButtonStyle()
        .disabled(!canSave)

        Button {
            withAnimation(.snappy) { measure.clear() }
        } label: {
            toolbarIcon("Stop measuring", systemImage: "xmark")
        }
    }

    @ViewBuilder
    private func details(_ reading: MeasureReading?, measure: MeasureSession) -> some View {
        if measure.isActive {
            Text("Move the map to put the crosshair on the other point.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 8) {
            pointRow("From", coordinate: reading?.reference)
            pointRow("To", coordinate: reading?.target)
            GridRow {
                fieldLabel(Text(verbatim: "TA"))
                Text(reading?.timingAdvanceText ?? .missingValue)
                    .font(.subheadline.monospacedDigit())
                    .lineLimit(valueLineLimit)
                    .minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .accessibilityLabel("Timing advance")
                    .accessibilityValue(reading?.timingAdvanceText.spokenWithCommas ?? "")
            }
        }
        if measure.isActive, !measure.saved.isEmpty {
            Button("Clear Saved Measurements", systemImage: "trash", role: .destructive) {
                withAnimation(.snappy) { measure.clearSaved() }
            }
            .buttonStyle(.borderless)
            .font(.subheadline)
        }
    }

    private func pointRow(_ title: LocalizedStringKey, coordinate: CLLocationCoordinate2D?) -> some View {
        let text: String = coordinate.map { coordinateFormat.format($0) } ?? .missingValue
        return GridRow {
            fieldLabel(Text(title))
            Text(text)
                .font(.subheadline.monospacedDigit())
                .lineLimit(valueLineLimit)
                .minimumScaleFactor(0.8)
                .contextMenu {
                    if let coordinate {
                        Button("Copy", systemImage: "doc.on.doc") { copy(coordinate) }
                    }
                }
                .accessibilityLabel(Text(title))
                .accessibilityValue(text)
                .accessibilityAction(named: "Copy coordinates") {
                    if let coordinate { copy(coordinate) }
                }
        }
    }

    private func fieldLabel(_ text: Text) -> some View {
        text
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }

    private func toolbarIcon(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
    }

    private func copy(_ coordinate: CLLocationCoordinate2D) {
        UIPasteboard.general.string = Formatting.rawCoordinate(coordinate)
        copies += 1
        AccessibilityNotification.Announcement(String(localized: "Coordinates copied")).post()
    }
}
