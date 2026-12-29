import CoreGraphics

enum BasemapColumns {
    static let margin: CGFloat = 12
    static let spacing: CGFloat = 4

    private static let shareOfTheNextStyle: ClosedRange<CGFloat> = 0.25...0.7

    static func width(in rowWidth: CGFloat, narrowest: CGFloat, count: Int) -> CGFloat {
        let room = rowWidth - margin
        let visible = room / (narrowest + spacing)
        let whole = visible.rounded(.down)
        let cut = visible - whole
        guard visible < CGFloat(count), !shareOfTheNextStyle.contains(cut) else { return narrowest }
        let wanted = (cut > shareOfTheNextStyle.upperBound ? whole : whole - 1) + shareOfTheNextStyle.upperBound
        return wanted > 1 ? room / wanted - spacing : narrowest
    }
}
