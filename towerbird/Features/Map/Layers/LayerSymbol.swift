import SwiftUI

enum LayerSymbol {
    case system(String)
    case wedge, link
}

struct LayerSymbolView: View {
    let symbol: LayerSymbol
    let size: CGFloat

    private var lineWidth: CGFloat { size * 0.11 }

    var body: some View {
        switch symbol {
        case let .system(name):
            Image(systemName: name)
                .font(.system(size: size, weight: .semibold))
        case .wedge:
            Wedge()
                .stroke(style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                .frame(width: size, height: size)
        case .link:
            LinkShape(lineWidth: lineWidth)
                .frame(width: size, height: size)
        }
    }
}

private struct Wedge: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height)
        return CompassPlane.wedge(center: CGPoint(x: rect.midX, y: rect.midY + radius / 2), radius: radius, bearing: 0, spread: 60)
    }
}

// One path, because glass tints a separate line and dots differently
private struct LinkShape: Shape {
    let lineWidth: CGFloat

    private static let endShare: CGFloat = 0.18

    func path(in rect: CGRect) -> Path {
        let radius = rect.width * Self.endShare
        let ends = [CGPoint(x: rect.minX + radius, y: rect.maxY - radius), CGPoint(x: rect.maxX - radius, y: rect.minY + radius)]
        var line = Path()
        line.addLines(ends)
        return ends.reduce(line.strokedPath(StrokeStyle(lineWidth: lineWidth))) { path, end in
            path.union(Path(ellipseIn: CGRect(x: end.x - radius, y: end.y - radius, width: radius * 2, height: radius * 2)))
        }
    }
}
