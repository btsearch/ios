import SwiftUI

private struct CellFreshnessMark: View {
    let cell: Cell
    let freshness: Cell.Freshness

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    var body: some View {
        CellTag(text: date.map(Formatting.dayMonth) ?? "", systemImage: systemImage, tint: freshness == .new ? Color.positive : Color.caution)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(description)
            .tooltip(description)
    }

    private var date: Date? { freshness == .new ? cell.createdAt : cell.updatedAt }

    private var systemImage: String {
        guard differentiateWithoutColor else { return "clock" }
        return freshness == .new ? "plus" : "pencil"
    }

    private var description: String {
        let day = date.map(Formatting.shortDate) ?? ""
        return freshness == .new
            ? String(localized: "Added \(day)", comment: "Tooltip on a cell added in the last 30 days")
            : String(localized: "Updated \(day)", comment: "When a station or cell last changed, such as Updated yesterday")
    }
}

struct CellNotes: View {
    let cell: Cell
    var noteMaxWidth: CGFloat = 128

    var body: some View {
        HStack(spacing: 6) {
            if let note = cell.tableNote {
                WidthLimit(width: noteMaxWidth) {
                    Text(verbatim: note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .tooltip(note)
            }
            Group {
                switch cell.supportFlag {
                case .supportsIot?: CellTag(text: "IoT", systemImage: "wifi", tint: .accentText)
                case .supportsRedCap?: CellTag(text: "RedCap", systemImage: "battery.25percent", tint: .caution)
                case nil: EmptyView()
                }
            }
            .allowsHitTesting(false)
            if let freshness = cell.freshness {
                CellFreshnessMark(cell: cell, freshness: freshness)
            }
        }
    }
}

// Unlike `frame(maxWidth:)`, no wider than its content
private struct WidthLimit: Layout {
    let width: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews[0].sizeThatFits(ProposedViewSize(width: min(proposal.width ?? width, width), height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct CellTag: View {
    let text: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
            Text(verbatim: text)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(tint.opacity(0.14), in: .capsule)
        .fixedSize()
    }
}

extension Cell {
    fileprivate var tableNote: String? { notes?.nonBlankValue }

    fileprivate var supportFlag: CellFlag? {
        guard let flag = rat.flag, value(of: flag) == true else { return nil }
        return flag
    }

    var hasTableNotes: Bool { tableNote != nil || supportFlag != nil || freshness != nil }
}
