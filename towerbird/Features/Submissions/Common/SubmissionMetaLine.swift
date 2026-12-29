import SwiftUI

struct SubmissionMetaLine: View {
    let submission: Submission
    var showsCellCounts = false

    var body: some View {
        SpacedParts {
            Text(submission.action.title)
                .foregroundStyle(.secondary)
            if showsCellCounts {
                SubmissionCellCounts(cells: submission.changes.cells)
            }
            Text(submission.status.title)
                .fontWeight(.medium)
                .foregroundStyle(submission.status.tint)
            Text(Formatting.relative(submission.createdAt))
                .foregroundStyle(.secondary)
                .tooltip(Formatting.fullDateTime(submission.createdAt))
                .accessibilityHint("Shows the exact time.")
        }
        .font(.subheadline)
        .lineLimit(1)
    }
}

private struct SubmissionCellCounts: View {
    let cells: [Submission.CellEntry]

    var body: some View {
        let added = count(.create), updated = count(.update), removed = count(.delete)
        HStack(spacing: 0) {
            Text(verbatim: String(added)).foregroundStyle(.green)
            slash
            Text(verbatim: String(updated)).foregroundStyle(Color.changed)
            slash
            Text(verbatim: String(removed)).foregroundStyle(.red)
        }
        .fontWeight(.semibold)
        .monospacedDigit()
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Cells: \(added) added, \(updated) updated, \(removed) removed"))
    }

    private var slash: some View {
        Text(verbatim: "/").foregroundStyle(.secondary)
    }

    private func count(_ action: Submission.Action) -> Int {
        cells.count(where: { $0.action == action })
    }
}
