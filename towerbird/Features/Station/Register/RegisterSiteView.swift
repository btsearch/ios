import SwiftUI

struct RegisterSiteView: View {
    @Bindable var model: RegisterSiteModel
    let source: Binding<StationSource>?

    @Environment(AppModel.self) private var app

    var body: some View {
        StationPanel(model: model, source: source) { site in
            content(site)
        }
        .editorSheet(item: $model.newStation) { editor, showSubmissions in
            if let site = model.site.value {
                NewStationEditorView(start: .register(site), editor: editor, onShowSubmissions: showSubmissions, onSubmitted: {})
            }
        }
    }

    private func content(_ site: OfficialSite) -> some View {
        let catalog = app.catalog
        let brand = catalog.brand(forOperatorID: site.operatorId)
        let subject = StationSubject(site: site, catalog: catalog)
        let identity = StationIdentity(site, catalog: catalog)
        let capabilities = catalog.capabilities(of: site)

        return StationPanelPage(
            hero: site.location.map { StationHeroMap(coordinate: $0.coordinate, directions: site.directions, brand: brand, ring: site.isInService ? .standard : .awaitingCells) },
            title: subject.title,
            identity: identity,
            shareURL: app.server.mapPage(for: site),
            scroll: model.scroll,
            reload: { await model.reload(using: app) }
        ) {
            // The map's copy can be minutes old, so this waits for the record itself
            if model.isSiteFresh, site.stationId == nil, app.offers(.submissions), capabilities.acceptsSubmissions {
                SignInGate(reason: "Sign in to propose a new station.") {
                    model.newStation = NewStationEditor()
                } label: {
                    Label("Create Station", systemImage: "plus")
                }
            }
        } header: {
            StationIdentityHeader(
                identity: identity,
                source: source,
                registerName: model.registerName(catalog: catalog)
            )
        } content: { metrics in
            StationActionTiles(
                following: model.following,
                terrain: capabilities.supportsTerrain ? TerrainRoute(target: subject.target, coordinate: site.location?.coordinate, receiverBounds: capabilities.receiverBounds) : nil,
                watchFailed: { model.actionError = $0 }
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 22)

            details(site, brand: brand, subject: subject, isWide: metrics.isWide)
                .padding(.bottom, 32)
        }
    }

    @ViewBuilder
    private func details(_ site: OfficialSite, brand: OperatorBrand, subject: StationSubject, isWide: Bool) -> some View {
        let permits = (site.permits ?? []).sorted(by: PermitOrder.precedes)
        let officialSource = app.catalog.officialSource(of: site)
        if isWide {
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 22) {
                    infoGroups(site, subject: subject)
                    PermitDirectionsCard(permits: permits, color: brand.color)
                }
                .frame(maxWidth: .infinity, alignment: .top)
                VStack(spacing: 22) {
                    permitList(permits, source: officialSource)
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        } else {
            VStack(spacing: 22) {
                infoGroups(site, subject: subject)
                PermitDirectionsCard(permits: permits, color: brand.color)
                permitList(permits, source: officialSource)
            }
        }
    }

    @ViewBuilder
    private func permitList(_ permits: [Permit], source: OfficialSource?) -> some View {
        RegisterPermitsCard(permits: permits, sourceName: source?.shortName)
        if let source {
            OfficialSourceCredit(source: source)
        }
    }

    @ViewBuilder
    private func infoGroups(_ site: OfficialSite, subject: StationSubject) -> some View {
        let place = StationPlace(site, catalog: app.catalog)
        let objectID = site.location?.sourceRef?.nonBlankValue
        if place != nil || site.code != nil || objectID != nil {
            StationPlaceCard(place: place, displayID: site.code) {
                if let objectID {
                    DetailRow("Object ID", value: objectID, monospaced: true)
                }
            }
        }

        EMFReportsSection(reports: model.emfReports, subject: subject)
    }
}
