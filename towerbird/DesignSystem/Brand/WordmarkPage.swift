import SwiftUI

struct WordmarkPage<HeaderText: View, Content: View>: View {
    let spansWindow: Bool
    @ViewBuilder let headerText: HeaderText
    @ViewBuilder let content: Content

    @State private var barOpacity: Double = 0

    private static var barFade: CGFloat { 24 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                WordmarkHeader(spansWindow: spansWindow) { headerText }
                content
            }
            .padding(.bottom, 24)
        }
        .onScrollGeometryChange(for: Double.self) { geometry in
            min(max((geometry.contentOffset.y + geometry.contentInsets.top) / Self.barFade, 0), 1)
        } action: { barOpacity = $1 }
        .overlay(alignment: .top) {
            Color.clear
                .frame(height: 0)
                .background(Color.brandTeal.opacity(spansWindow ? barOpacity : 0), ignoresSafeAreaEdges: [.top, .horizontal])
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .softTopScrollEdge(hidden: spansWindow)
        .toolbar(removing: .title)
        .toolbarColorScheme(spansWindow ? .dark : nil, for: .navigationBar)
    }
}

private struct WordmarkHeader<HeaderText: View>: View {
    let spansWindow: Bool
    @ViewBuilder let text: HeaderText

    private static var faintTeal: Color { Color(uiColor: UIColor(hex: 0x0A6186)) }
    private static var sky: Color { Color(uiColor: UIColor(hex: 0x5CC6F2)) }
    // Covers the bars above and what a pull down uncovers
    private static var roomAbove: CGFloat { 1000 }

    private var corners: RectangleCornerRadii {
        let top: CGFloat = spansWindow ? 0 : 32
        return RectangleCornerRadii(topLeading: top, bottomLeading: 32, bottomTrailing: 32, topTrailing: top)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 4) {
                Image(.wordmark)
                    .resizable()
                    .scaledToFit()
                    .accessibilityLabel(Text(verbatim: "towerbird"))
                    .accessibilityAddTraits(.isHeader)
                Wave()
                    .stroke(Self.sky, lineWidth: 4.5)
                    .frame(height: 13)
                    .clipped()
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: 320)
            text
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, spansWindow ? 12 : 26)
        .padding(.bottom, 26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            Color.brandTeal
                .overlay(alignment: .bottomTrailing) {
                    Image(.birdOnBars)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 236)
                        .foregroundStyle(Self.faintTeal)
                        .offset(x: 22, y: 22)
                        .accessibilityHidden(true)
                }
                .clipShape(.rect(cornerRadii: corners, style: .continuous))
                .padding(.top, spansWindow ? -Self.roomAbove : 0)
                .ignoresSafeArea(edges: spansWindow ? .horizontal : [])
        }
        .padding(.horizontal, spansWindow ? 0 : 16)
    }
}

private struct Wave: Shape {
    private static let halfWave: CGFloat = 22
    private static let bend: CGFloat = 9

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            for index in 0...Int(rect.width / Self.halfWave) {
                let start = rect.minX + CGFloat(index) * Self.halfWave
                path.addQuadCurve(
                    to: CGPoint(x: start + Self.halfWave, y: rect.midY),
                    control: CGPoint(x: start + Self.halfWave / 2, y: rect.midY + (index.isMultiple(of: 2) ? Self.bend : -Self.bend))
                )
            }
        }
    }
}
