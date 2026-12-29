import SwiftUI

extension EditStationView {
    var partner: Operator? {
        draft.station == nil ? nil : app.catalog.partner(ofOperatorID: draft.operatorID)
    }

    struct SiteIDQuery: Hashable {
        let siteID: String
        let operatorID: Int
    }

    private struct SiteIDAnswerKey: Hashable {
        let host: String
        let query: SiteIDQuery
    }

    static let minSiteIDQueryLength = 2
    private static var siteIDAnswers = RecentCache<SiteIDAnswerKey, Station?>(lifetime: 30, capacity: 32)

    // The search is rate limited, so only for new stations and from a few characters
    var siteIDQuery: SiteIDQuery? {
        guard draft.isNewStation, let operatorID = draft.operatorID else { return nil }
        let siteID = draft.siteID.replacingOccurrences(of: "\"", with: "").trimmingCharacters(in: .whitespaces)
        guard siteID.count >= Self.minSiteIDQueryLength else { return nil }
        return SiteIDQuery(siteID: siteID, operatorID: operatorID)
    }

    var informationSection: some View {
        let kinds = draft.conventions.identifierKinds
        return Section {
            LabeledContent("Station ID") {
                TextField("Station ID", text: Binding(get: { draft.siteID }, set: { draft.setSiteID($0) }))
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
            }
            if let existing = sameIDStation {
                VStack(alignment: .leading, spacing: 8) {
                    Label {
                        Text("Station \(existing.displayID) is already in the database")
                    } icon: {
                        Image(systemName: "info.circle")
                    }
                    .font(.subheadline)
                    Button("Edit the Existing Station") { existingStation = existing }
                        .buttonStyle(.borderless)
                }
            }
            if kinds.contains(.operatorName) {
                LabeledContent(StationIdentifierKind.operatorName.label(operator: draft.conventions.operatorShortLabel)) {
                    identifierField(.operatorName, placeholder: "Optional")
                }
            }
            if kinds.contains(.networksId) {
                LabeledContent(StationIdentifierKind.networksId.label()) {
                    identifierField(.networksId, placeholder: "e.g. 12345")
                        .keyboardType(.numberPad)
                        .monospacedDigit()
                }
            }
            if kinds.contains(.networksName) {
                LabeledContent(StationIdentifierKind.networksName.label()) {
                    identifierField(.networksName, placeholder: "Optional")
                }
            }
            if kinds.contains(.networksId), let partner {
                Button {
                    Task { await fetchPartnerIdentifiers() }
                } label: {
                    fetchLabel(Text("Fetch from \(partner.shortLabel)"), fetch: .identifiers, icon: OperatorBadge(brand: app.catalog.brand(forOperatorID: partner.id), size: 22))
                }
                .disabled(runningFetch != nil)
            }
            Picker("Backhaul", selection: Binding(get: { draft.backhaul.medium }, set: { draft.setBackhaulMedium($0) })) {
                Text("Not set").tag(BackhaulMedium?.none)
                ForEach(BackhaulMedium.allCases, id: \.self) { medium in
                    Text(medium.title).tag(Optional(medium))
                }
            }
            .pickerStyle(.menu)
            if draft.backhaul.medium != nil {
                LabeledContent("Speed (Mbps)") {
                    TextField("Optional", text: Binding(get: { draft.backhaul.speed }, set: { draft.setBackhaulSpeed($0) }))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
            }
            if draft.backhaul.medium == .microwave {
                LabeledContent("Model") {
                    TextField("Optional", text: Binding(get: { draft.backhaul.model }, set: { draft.setBackhaulModel($0) }))
                        .multilineTextAlignment(.trailing)
                }
            }
            TextField("Notes", text: Binding(get: { draft.notes }, set: { draft.setNotes($0) }), axis: .vertical)
                .lineLimit(3...6)
        } header: {
            Text("Station information")
        } footer: {
            footerMessages(outcome: identifierOutcome, validation: draft.siteIDMessage ?? draft.identifierMessage ?? draft.backhaulMessage)
        }
    }

    func checkSiteID() async {
        guard let query = siteIDQuery else {
            sameIDStation = nil
            return
        }
        let answerKey = SiteIDAnswerKey(host: app.server.host, query: query)
        if let recent = Self.siteIDAnswers.value(for: answerKey) {
            sameIDStation = recent
            return
        }
        if let shown = sameIDStation, shown.siteId != query.siteID || shown.operatorId != query.operatorID { sameIDStation = nil }
        try? await Task.sleep(for: InputPause.typing)
        guard !Task.isCancelled else { return }
        let match: Station?
        do {
            match = try await app.service.stationWithSiteID(query.siteID, operatorID: query.operatorID)
        } catch {
            return
        }
        Self.siteIDAnswers.remember(match, for: answerKey)
        guard !Task.isCancelled else { return }
        sameIDStation = match
    }

    func identifierField(_ kind: StationIdentifierKind, placeholder: LocalizedStringKey) -> some View {
        TextField(placeholder, text: Binding(
            get: { draft.identifiers[kind] ?? "" },
            set: {
                draft.setIdentifier($0, for: kind)
                identifierOutcome = nil
            }
        ))
        .multilineTextAlignment(.trailing)
        .autocorrectionDisabled()
        .textInputAutocapitalization(.characters)
    }

    func fetchPartnerIdentifiers() async {
        runningFetch = .identifiers
        defer { runningFetch = nil }
        let outcome: FetchOutcome
        do {
            if let sibling = try await partnerSibling(), draft.copyIdentifiers(from: sibling) {
                outcome = .identifiersFetched
            } else {
                outcome = .identifiersNotFound
            }
        } catch {
            outcome = .identifiersFailed
        }
        withAnimation { identifierOutcome = outcome }
    }
}
