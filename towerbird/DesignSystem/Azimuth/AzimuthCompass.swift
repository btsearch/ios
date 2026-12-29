import SwiftUI

struct AzimuthCompass: View {
    struct Direction: Identifiable, Hashable {
        let azimuth: Azimuth
        var isIndoor = false
        var spread: Double = 26
        var id: Azimuth { azimuth }
    }

    let directions: [Direction]
    let color: Color
    var title: LocalizedStringKey = "Azimuths"
    var size: CGFloat = 224
    var selection: Binding<Azimuth?>?

    private static let box: CGFloat = 208
    private static let rim: CGFloat = 58
    private static let innerRing: CGFloat = 29
    private static let omniRing: CGFloat = 21
    private static let northRadius: CGFloat = 71
    private static let labelRadius: CGFloat = 88
    private static let omniLabelOffset: CGFloat = 35
    private static let labelGap: Double = 24
    private static let maxSpreadPasses = 48

    private var unique: [Direction] {
        directions.uniqued(by: \.id)
    }

    private var selectedID: Azimuth? { selection?.wrappedValue }

    var body: some View {
        let scale = size / Self.box
        ZStack {
            Canvas { context, canvas in
                draw(in: &context, size: canvas)
            }
            .accessibilityHidden(true)

            ForEach(labels(scale: scale)) { label in
                labelView(label.direction)
                    .position(label.point)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func draw(in context: inout GraphicsContext, size canvas: CGSize) {
        let scale = canvas.width / Self.box
        let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
        let separator = Color(uiColor: .separator)

        context.fill(circle(Self.rim, center, scale), with: .color(Color.primary.opacity(0.05)))
        context.stroke(circle(Self.rim, center, scale), with: .color(separator), lineWidth: 1)
        context.stroke(circle(Self.innerRing, center, scale), with: .color(separator.opacity(0.5)), lineWidth: 0.75)

        for index in 0..<12 {
            let degrees = Double(index) * 30
            let length: CGFloat = index % 3 == 0 ? 6 : 3
            var tick = Path()
            tick.move(to: Self.point(degrees, Self.rim, center, scale))
            tick.addLine(to: Self.point(degrees, Self.rim - length, center, scale))
            context.stroke(tick, with: .color(Color.secondary), lineWidth: 1)
        }
        context.draw(
            Text("N", comment: "Compass north").font(.system(size: 10 * max(scale, 1), weight: .bold)).foregroundStyle(Color.secondary),
            at: Self.point(0, Self.northRadius, center, scale)
        )

        for direction in unique {
            draw(direction, in: &context, center: center, scale: scale)
        }

        context.fill(circle(3, center, scale), with: .color(color))
    }

    private func draw(_ direction: Direction, in context: inout GraphicsContext, center: CGPoint, scale: CGFloat) {
        let isSelected = selectedID == direction.id
        let isDimmed = selectedID != nil && !isSelected
        let fill: Double = if isSelected {
            0.62
        } else if isDimmed {
            0.12
        } else if direction.isIndoor {
            0.1
        } else {
            0.3
        }
        let strokeOpacity: Double = isDimmed ? 0.45 : 1
        let style = StrokeStyle(lineWidth: direction.azimuth == .omni ? 1.5 : 1, dash: direction.isIndoor ? [3 * scale, 2.5 * scale] : [])

        let shape: Path
        if let azimuth = direction.azimuth.degrees {
            let wedge = CompassPlane.wedge(center: center, radius: Self.rim * scale, bearing: Double(azimuth), spread: direction.spread)
            context.fill(wedge, with: .color(color.opacity(fill)))
            shape = wedge
        } else {
            shape = circle(Self.omniRing, center, scale)
            if isSelected { context.fill(shape, with: .color(color.opacity(0.3))) }
        }
        if isSelected {
            context.stroke(shape, with: .color(Color.primary), lineWidth: 1.5)
        } else {
            context.stroke(shape, with: .color(color.opacity(strokeOpacity)), style: style)
        }
    }

    private func circle(_ radius: CGFloat, _ center: CGPoint, _ scale: CGFloat) -> Path {
        let r = radius * scale
        return Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
    }

    private static func point(_ degrees: Double, _ radius: CGFloat, _ center: CGPoint, _ scale: CGFloat) -> CGPoint {
        CompassPlane.point(bearing: degrees, distance: radius * scale, from: center)
    }

    private struct PlacedLabel: Identifiable {
        let direction: Direction
        let point: CGPoint
        var id: Azimuth { direction.id }
    }

    private func labels(scale: CGFloat) -> [PlacedLabel] {
        let center = CGPoint(x: size / 2, y: size / 2)
        let pointed = unique.filter { $0.azimuth != .omni }
        let angles = Self.spread(pointed.map { Double($0.azimuth.degrees ?? 0) })
        var placed = zip(pointed, angles).map { direction, angle in
            PlacedLabel(direction: direction, point: Self.point(angle, Self.labelRadius, center, scale))
        }
        if let omni = unique.first(where: { $0.azimuth == .omni }) {
            placed.append(PlacedLabel(direction: omni, point: CGPoint(x: center.x, y: center.y + Self.omniLabelOffset * scale)))
        }
        return placed
    }

    private static func spread(_ angles: [Double]) -> [Double] {
        let count = angles.count
        guard count > 1 else { return angles }
        let gap = min(labelGap, 360 / Double(count))
        let order = angles.indices.sorted { angles[$0] < angles[$1] }
        var result = angles
        for _ in 0..<maxSpreadPasses {
            var moved = false
            for position in 0..<count {
                let current = order[position]
                let next = order[(position + 1) % count]
                var distance = result[next] - result[current]
                if position == count - 1 { distance += 360 }
                guard distance < gap else { continue }
                let push = (gap - distance) / 2
                result[current] -= push
                result[next] += push
                moved = true
            }
            if !moved { break }
        }
        return result
    }

    @ViewBuilder
    private func labelView(_ direction: Direction) -> some View {
        let isSelected = selectedID == direction.id
        let chip = Text(direction.azimuth.shortTitle)
            .font(.system(size: 11.5, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 6)
            .frame(minWidth: 34, minHeight: 20)
            .background(isSelected ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground), in: .capsule)
            .overlay {
                if !isSelected {
                    Capsule().strokeBorder(Color(uiColor: .separator), lineWidth: 0.5)
                }
            }
        let accessibilityText = direction.azimuth.degrees.map { String(localized: "\($0) degrees") } ?? direction.azimuth.title

        if let selection {
            Button {
                withAnimation(.snappy) { selection.wrappedValue = isSelected ? nil : direction.id }
            } label: {
                chip
                    .padding(8)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else {
            chip
                .accessibilityLabel(accessibilityText)
        }
    }
}
