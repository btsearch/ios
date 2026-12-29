import SwiftUI

extension EditStationView {
    @ViewBuilder
    func footerMessages(outcome: FetchOutcome?, validation: String?) -> some View {
        if outcome != nil || validation != nil {
            VStack(alignment: .leading, spacing: 6) {
                if let outcome { Text(outcome.message) }
                if let validation { Text(validation).foregroundStyle(.red) }
            }
        }
    }

    func fetchLabel(_ title: Text, fetch: Fetch, icon: some View) -> some View {
        HStack {
            Label { title } icon: { icon }
            Spacer(minLength: 8)
            if runningFetch == fetch {
                ProgressView()
            }
        }
    }

    func partnerSibling() async throws -> Station? {
        if let siblings { return siblings.first }
        guard let id = draft.station?.id else { return nil }
        let fetched = try await app.service.siblings(stationID: id)
        siblings = fetched
        return fetched.first
    }
}
