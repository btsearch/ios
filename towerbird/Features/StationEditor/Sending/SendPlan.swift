import Foundation

@MainActor
struct SendPlan {
    let delivery: Delivery
    let changeCount: Int
    let issue: DraftIssue?
    let isDirty: Bool
    let canSend: Bool

    init(draft: StationDraft, delivery: Delivery, sending: SubmissionSending, rules: CellRules) {
        self.delivery = delivery
        changeCount = draft.changeCount(of: draft.changes())
        issue = draft.isRemoval ? nil : draft.validationIssue(rules: rules)
        let hasNewWork: Bool
        let sendsForm: Bool
        if sending.isLocked {
            hasNewWork = sending.mayHaveStrays || draft.photos.hasUnsentWork || draft.photos.changedPicks(for: draft.action) != nil
            sendsForm = false
            isDirty = hasNewWork
        } else {
            switch delivery {
            case .submit:
                hasNewWork = draft.isRemoval || changeCount > 0
                sendsForm = !draft.isRemoval
            case let .save(_, patch):
                hasNewWork = !patch.isEmpty || draft.photos.hasUnsentWork
                sendsForm = !patch.replaced.isEmpty
            }
            isDirty = draft.isTouched
        }
        canSend = !draft.photos.isAdding && hasNewWork && (!sendsForm || (issue == nil && changeCount > 0))
    }
}
