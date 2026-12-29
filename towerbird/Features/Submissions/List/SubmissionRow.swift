import SwiftUI

struct SubmissionRow: View {
    let submission: Submission

    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            OperatorBadge(brand: app.catalog.brand(forOperatorID: submission.operatorId), size: 36)
            VStack(alignment: .leading, spacing: 4) {
                Group {
                    if let parts = app.catalog.titleParts(for: submission) {
                        StationTitle(operatorName: parts.operatorName, siteID: parts.siteID)
                    } else {
                        Text(verbatim: Submission.Action.create.title)
                            .lineLimit(1)
                    }
                }
                .font(.body)
                SubmissionMetaLine(submission: submission, showsCellCounts: true)
                if let note = submission.reviewNote {
                    Text(note)
                        .font(.subheadline)
                        .lineLimit(2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 10, style: .continuous))
                        .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
