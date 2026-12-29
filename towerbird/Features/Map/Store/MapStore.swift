import MapKit
import Network
import Observation
import os
import SwiftUI

@MainActor
@Observable
final class MapStore {
    enum Panel {
        case filters, layers, trails, coverage
    }

    private(set) var drawnLayers: Set<MapLayer> = []
    private(set) var searchPoint: CLLocationCoordinate2D?
    private(set) var focusMemory = StationFocusMemory() {
        didSet {
            if focusMemory.focus?.stationID != oldValue.focus?.stationID {
                stationPage = focusMemory.focus.map(newPage)
                sheetContentDidChange()
            }
            if focusMemory.focus != oldValue.focus { present() }
        }
    }
    private(set) var selection: MapSelection? {
        didSet {
            estimatedPage = newEstimatedPage()
            present()
            updateCoveredSides()
            openStationsDidChange()
        }
    }
    // Outlives the selection, so the sheet keeps its content while it slides away
    private(set) var presented: PresentedSelection?
    private(set) var presentedPanel: Panel?
    private(set) var panelFits: [MapPanelContent: MapPanelFit] = [:]
    private(set) var effectiveSource: MapFilters.Source = .database
    private(set) var openedPlannedEMF: PlannedEMFSpot?
    var panel: Panel? {
        didSet {
            guard panel != oldValue else { return }
            if panel != nil, isPanelExpanded { isPanelExpanded = false }
            present()
            updateCoveredSides()
        }
    }
    var isPanelExpanded = false
    var isUnderSearchResults = false {
        didSet { if isUnderSearchResults != oldValue { updateCoveredSides() } }
    }
    let sheetPages = PageStack()
    var isSheetExpanded = false {
        didSet {
            guard !isSheetExpanded else { return }
            if !sheetPages.path.isEmpty { sheetPages.path = [] }
            estimatedOperatorsDidChange()
        }
    }

    var filters: MapFilters {
        get { listMode.shown == nil ? shared.main : listMode.filters }
        set {
            guard listMode.shown != nil else {
                shared.main = newValue
                return
            }
            let old = listMode.filters
            listMode.filters = newValue
            activeFiltersDidChange(from: old)
        }
    }

    var licenseeIDs: Set<Int> = [] {
        didSet { if licenseeIDs != oldValue { scheduleLinks(after: .zero) } }
    }

    var showsStations = MapDefaults.showsStations {
        didSet {
            guard showsStations != oldValue else { return }
            MapDefaults.showsStations = showsStations
            schedulePins(after: .zero, force: false)
            loadOpenPins()
        }
    }

    var visibleLayers: Set<MapLayer> = MapDefaults.visibleLayers {
        didSet {
            guard visibleLayers != oldValue else { return }
            MapDefaults.visibleLayers = visibleLayers
            updateDrawnLayers()
            if isShowing(.azimuths) != oldValue.contains(.azimuths) {
                schedulePins(after: .zero, force: false)
            }
            if isShowing(.microwaveLinks) != oldValue.contains(.microwaveLinks) {
                if !isShowing(.microwaveLinks), case .links = selection { select(nil) }
                scheduleLinks(after: .zero)
            }
            if isShowing(.plannedEMF) != oldValue.contains(.plannedEMF) {
                if !isShowing(.plannedEMF), case .plannedEMF = selection { select(nil) }
                schedulePlannedEMF(after: .zero)
            }
        }
    }

    var layerPreferences = MapLayerPreferences.load() {
        didSet {
            guard layerPreferences != oldValue else { return }
            layerPreferences.save()
            observed.coverage.wedgeMeters = layerPreferences.azimuthLength
            updateDrawnLayers()
            schedulePins(after: .zero, force: false)
            scheduleLinks(after: .zero)
            schedulePlannedEMF(after: .zero)
        }
    }

    let controller: MapController
    let microwaveLinks: MicrowaveLinkStore
    let plannedEMF: PlannedEMFStore
    let measure = MeasureSession()
    let observed: ObservedMap

    var list: MapListMode.Shown? { listMode.shown }
    var pins: [MapPin] { pinStore.pins }
    var isLoading: Bool { pinStore.isLoading || (pinStore.isHolding && countries.lookupError == nil) }
    var errorMessage: String? { (pinStore.error ?? (pinStore.isHolding ? countries.lookupError : nil))?.localizedDescription }
    var isRefusedToGuests: Bool {
        pinStore.isRefused || (pinStore.isHolding && (countries.lookupError as? APIError)?.isUnauthorized == true)
    }

    var countriesInView: [Country] { countries.inView }
    var supportsRegister: Bool { countries.hasRegister }

    func pin(for selection: MapSelection?) -> MapPin? {
        guard let selection else { return nil }
        return pins.first { $0.id == selection }
    }

    func missesCountries(_ layer: MapLayer) -> Bool {
        guard let capability = layer.countryCapability else { return false }
        return countriesInView.contains { !$0[keyPath: capability] }
    }

    var filterContext: FilterContext {
        FilterContext(
            filters: Binding(get: { self.filters }, set: { self.filters = $0 }),
            source: effectiveSource,
            defaultStatuses: MapFilters.defaultStatuses,
            countriesOnMap: shared.countriesOnMap,
            register: supportsRegister || filters.source == .register
                ? FilterContext.Register(name: countries.registerName, bandLabels: countries.registerBandLabels, coversEveryCountry: countriesInView.allSatisfy(\.hasRegister))
                : nil,
            licensees: FilterContext.Licensees(
                isOffered: isShowing(.microwaveLinks),
                all: { [microwaveLinks] in microwaveLinks.licensees },
                selection: Binding(get: { self.licenseeIDs }, set: { self.licenseeIDs = $0 }),
                load: { [microwaveLinks] in microwaveLinks.loadLicensees() }
            ),
            summary: { self.summary }
        )
    }

    var summary: MapSummary {
        let showsLinks = isShowing(.microwaveLinks) && !microwaveLinks.groups.isEmpty
        return MapSummary(
            shown: pinStore.countInView ?? pins.count,
            total: pinStore.countInView ?? pinStore.total,
            countsLocations: loadsStations,
            isLoading: isLoading,
            errorMessage: errorMessage ?? listMode.itemsError ?? microwaveLinks.errorMessage,
            source: loadsStations ? effectiveSource : .database,
            registerName: countries.registerName,
            links: showsLinks ? microwaveLinks.groups.count : nil,
            linksTruncated: showsLinks && microwaveLinks.isTruncated,
            plannedEMFLoading: isShowing(.plannedEMF) && plannedEMF.isLoading,
            plannedEMFFailed: isShowing(.plannedEMF) && plannedEMF.error != nil && !plannedEMF.isLoading && !(pins.isEmpty && isLoading),
            estimatedSitesFailed: observed.estimatedSitesFailed && !(pins.isEmpty && isLoading)
        )
    }

    func plannedEMFSpot(_ id: String) -> PlannedEMFSpot? {
        plannedEMF.spot(id) ?? (openedPlannedEMF?.id == id ? openedPlannedEMF : nil)
    }

    func plannedEMFEntries(forStationIDs ids: Set<Int>) -> [PlannedEMFMeasurement] {
        guard drawnLayers.contains(.plannedEMF), !ids.isEmpty else { return [] }
        return plannedEMF.entries(forStationIDs: ids)
    }

    var stationFocus: StationFocus? { focusMemory.focus }

    var focusedWedges: FocusedWedges? {
        guard let stationFocus, let focusedLocation = focusMemory.location, focusedLocation.id == stationFocus.locationID,
              let station = focusedLocation.stations?.first(where: { $0.id == stationFocus.stationID }),
              station.sectors?.isEmpty == false else { return nil }
        let catalog = catalog
        let sectors = StationBandChips.sectors(of: station, matching: stationFocus.band) { catalog.band($0) }
        guard !sectors.isEmpty else { return nil }
        return FocusedWedges(location: focusedLocation, sectors: sectors, brand: catalog.brand(forOperatorID: station.operatorId))
    }

    var isFollowingUser: Bool { controller.isFollowing }
    var coveredSides: UIEdgeInsets { controller.coveredSides }

    private let catalog: Catalog
    private let records: RecordCache
    private let shared: SharedFilterState
    private let listMode: MapListMode
    private let countries: MapCountries
    private let pinStore: MapPinStore
    private let camera: CameraPlacement
    @ObservationIgnored private var region: MKCoordinateRegion?
    @ObservationIgnored private(set) var zoom: Double = 0
    @ObservationIgnored private var flightTask: Task<Void, Never>?
    @ObservationIgnored private var stationPage: StationPage?
    @ObservationIgnored private var estimatedPage: StationPage?
    @ObservationIgnored private var focusedLocationTask: Task<Void, Never>?
    @ObservationIgnored private let pathMonitor = NWPathMonitor()
    @ObservationIgnored private var isOffline = false

    init(service: TowerbirdService, catalog: Catalog, records: RecordCache, server: Server, filters shared: SharedFilterState, lists: ListsStore, auth: AuthManager) {
        self.catalog = catalog
        self.records = records
        self.shared = shared
        controller = MapController(home: MapController.home(for: catalog.countries), regionKey: server.storage.key(.mapRegion))
        microwaveLinks = MicrowaveLinkStore(service: service, catalog: catalog, server: server)
        plannedEMF = PlannedEMFStore(service: service, catalog: catalog)
        listMode = MapListMode(service: service, lists: lists)
        countries = MapCountries(service: service, catalog: catalog, shared: shared)
        observed = ObservedMap(service: service, catalog: catalog, records: records, server: server, auth: auth, shared: shared)
        pinStore = MapPinStore(service: service, catalog: catalog, records: records)
        camera = CameraPlacement(controller: controller, coverage: observed.coverage)
        observeSources()
        observeAccount(auth, lists: lists)
        observeConnection()
        observeMap()
    }

    private func observeSources() {
        pinStore.onPinsChange = { [weak self] in
            guard let self else { return }
            plannedEMF.link(to: pins)
        }
        pinStore.onPinsSet = { [weak self] in self?.updateCountries() }
        pinStore.isStillOpen = { [weak self] id in
            guard let self else { return false }
            return !loadsStations && openPinIDs.contains(id)
        }
        pinStore.onOpenPin = { [weak self] pin in
            guard let self, pin.id == selection else { return }
            camera.pinDidLoad(at: pin.coordinate, isSheetExpanded: isSheetExpanded)
        }
        countries.onAnswer = { [weak self] in self?.countriesDidAnswer() }
        shared.observeMain { [weak self] old in self?.mainFiltersDidChange(from: old) }
        catalog.observeLoads { [weak self] lookupsChanged in self?.catalogDidLoad(lookupsChanged: lookupsChanged) }
    }

    private func observeAccount(_ auth: AuthManager, lists: ListsStore) {
        auth.observeAccount { [weak self] change in
            guard let self else { return }
            defer { observed.coverage.accountDidChange() }
            switch change {
            case let .signedIn(replacing):
                if replacing { observed.accountDidChange() }
                reloadList()
                retry()
            case .signedOut:
                observed.accountDidChange()
                exitList()
            }
        }
        auth.observeAccountSwitch { [weak self] in self?.exitList() }
        lists.observeChanges { [weak self] change in
            switch change {
            case let .items(id): self?.listItemsDidChange(id)
            case let .deleted(id): self?.listWasDeleted(id)
            }
        }
    }

    private func observeConnection() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let isSatisfied = path.status == .satisfied
            Task { @MainActor in self?.connectionChanged(isSatisfied: isSatisfied) }
        }
        pathMonitor.start(queue: .main)
    }

    private func observeMap() {
        observed.selectedSiteID = { [weak self] in
            guard case let .estimatedSite(id) = self?.selection else { return nil }
            return id
        }
        observed.closeSite = { [weak self] in self?.select(nil) }
        observed.estimatedSites.onHeldChange = { [weak self] in self?.estimatedOperatorsDidChange() }
        observed.coverage.wedgeMeters = layerPreferences.azimuthLength
        observed.coverage.onFit = { [weak self] in self?.camera.fit($0) }
        measure.onActiveChange = { [weak self] in self?.updateCoveredSides() }
        controller.onResize = { [weak self] in self?.camera.mapDidResize() }
        observed.onCoverageChange = { [weak self] in self?.openStationsDidChange() }
        observed.start { [weak self, shared] in self?.filters ?? shared.main }
    }

    func isShowing(_ layer: MapLayer) -> Bool {
        visibleLayers.contains(layer)
    }

    func setShowing(_ layer: MapLayer, _ isOn: Bool) {
        if isOn {
            visibleLayers.insert(layer)
        } else {
            visibleLayers.remove(layer)
        }
    }

    func select(_ target: MapSelection?) {
        guard target != selection else { return }
        // Uncovering the map places its target again, which mustn't be the closing station
        camera.forgetPlace()
        selection = target
        sheetContentDidChange()
        if target == nil || target != stationFocus?.selection { clearFocus() }
        if case let .plannedEMF(id) = target {
            openedPlannedEMF = plannedEMF.spot(id)
        } else if openedPlannedEMF != nil {
            openedPlannedEMF = nil
        }
        observed.selectionDidChange(target)
        guard target != nil else { return }
        if searchPoint != nil { searchPoint = nil }
        if panel != nil { panel = nil }
    }

    func selectFromMap(_ touched: MapSelection?) {
        let target = touched.flatMap { isSelected($0) ? selection : $0 }
        flightTask?.cancel()
        if sidePanel != nil, panel != nil, target == nil || target == selection {
            if target != nil { panel = nil }
            return
        }
        guard target != selection else { return }
        releaseCamera()
        select(target)
        guard stationFocus == nil, case let .location(locationID) = target,
              let stationIDs = pin(for: target)?.stationIDs, stationIDs.count == 1 else { return }
        openStation(stationIDs[0], at: locationID, from: .pin)
    }

    func show(_ request: MapRequest, after delay: Duration) {
        switch request {
        case let .place(coordinate, framing, selection, station, marksPoint):
            focus(on: coordinate, framing: framing, select: selection, station: station, marksPoint: marksPoint, after: delay)
        case let .coverage(station, cellID):
            guard let location = station.location else { return }
            shared.main.source = .database
            showCoverage(of: .station(id: station.id, locationID: location.id), cellID: cellID, at: location.coordinate, after: delay)
        case let .estimatedCoverage(station, cellID):
            observed.cover(station)
            showCoverage(of: CoveragePlace(station), cellID: cellID, at: station.named.coordinate, after: delay)
        case let .list(list, coordinates):
            showList(list, coordinates: coordinates, after: delay)
        case let .matches(query):
            showMatches(of: query)
        }
    }

    func setCoverageShown(_ shown: Bool, of place: CoveragePlace) {
        guard shown else {
            observed.coverage.hide()
            return
        }
        observed.coverage.open(place)
        if sidePanel == nil { select(nil) }
    }

    func showBesidePanel(_ request: MapRequest) -> Bool {
        switch request {
        case let .coverage(station, cellID): showCoverageBesidePanel(of: station, cellID: cellID)
        case let .estimatedCoverage(station, cellID): showCoverageBesidePanel(of: station, cellID: cellID)
        case .place, .list, .matches: false
        }
    }

    private func showCoverageBesidePanel(of station: Station, cellID: Int?) -> Bool {
        guard hasOpenPanel, let location = station.location else { return false }
        openCoverageBesidePanel(of: .station(id: station.id, locationID: location.id), cellID: cellID, at: location.coordinate)
        return true
    }

    private func showCoverageBesidePanel(of station: EstimatedStation, cellID: Int?) -> Bool {
        guard hasOpenPanel else { return false }
        observed.cover(station)
        openCoverageBesidePanel(of: CoveragePlace(station), cellID: cellID, at: station.named.coordinate)
        return true
    }

    private var sidePanel: UIEdgeInsets? { camera.sidePanel }

    private var hasOpenPanel: Bool { sidePanel != nil && selection != nil }

    private func openCoverageBesidePanel(of place: CoveragePlace, cellID: Int?, at coordinate: CLLocationCoordinate2D) {
        let coverage = observed.coverage
        if let cellID, coverage.isShown(place), coverage.shown?.ready?.cell?.id == cellID { return }
        flightTask?.cancel()
        coverage.open(place, cellID: cellID, fits: !isInView(place, at: coordinate))
    }

    private func isInView(_ place: CoveragePlace, at coordinate: CLLocationCoordinate2D) -> Bool {
        let coverage = observed.coverage
        return coverage.isShown(place) && !coverage.isZoomedOut && region.map { BBox(region: $0).contains(coordinate) } == true
    }

    private func showCoverage(of place: CoveragePlace, cellID: Int?, at coordinate: CLLocationCoordinate2D, after delay: Duration) {
        exitList()
        camera.forgetTarget()
        select(nil)
        panel = nil
        searchPoint = nil
        flightTask?.cancel()
        let coverage = observed.coverage
        let isInView = isInView(place, at: coordinate)
        coverage.open(place, cellID: cellID, fits: !isInView, afterFlight: true)
        flightTask = Task { [weak self] in
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard let self, !Task.isCancelled else { return }
            if !isInView, coverage.shown?.ready == nil {
                await controller.fly(to: coordinate, framing: .place, under: .uncovered)
            }
            guard !Task.isCancelled else { return }
            coverage.flightDidEnd()
        }
    }

    func coverageSheetDidFit(_ contentHeight: CGFloat?) {
        camera.coverageSheetDidFit(contentHeight)
    }

    func selectionSheetDidFit(_ contentHeight: CGFloat, showing coordinate: CLLocationCoordinate2D?) {
        guard selection != nil else { return }
        camera.selectionSheetDidFit(contentHeight, showing: coordinate, isExpanded: isSheetExpanded)
    }

    func releaseCamera() {
        camera.release()
    }

    private func updateCoveredSides() {
        coverSides(isMeasuring: measure.isActive)
    }

    private func coverSides(isMeasuring: Bool) {
        camera.coverSides(isOpen: selection != nil || panel != nil || isUnderSearchResults, isMeasuring: isMeasuring)
    }

    func panelContent(_ content: MapPanelContent, didFit fit: MapPanelFit) {
        guard panelFits[content] != fit else { return }
        if case .selection = content {
            panelFits = panelFits.filter { if case .tool = $0.key { true } else { false } }
        }
        panelFits[content] = fit
    }

    func closePanel() {
        if panel != nil {
            panel = nil
        } else {
            select(nil)
        }
    }

    func closeEverything() {
        panel = nil
        select(nil)
    }

    var isPanelFull: Bool {
        switch panel {
        case nil: isSheetExpanded
        case .filters: true
        case .trails: false
        case .coverage, .layers: isPanelExpanded
        }
    }

    var isLegendInPanel: Bool {
        switch panel {
        case .coverage, .trails: return true
        case .filters, .layers: return false
        case nil:
            guard selection != nil, case .cell = sheetPages.path.last else { return false }
            return observed.coverage.shown?.ready?.cell != nil
        }
    }

    private func present() {
        if panel != nil || selection != nil, presentedPanel != panel { presentedPanel = panel }
        guard let selection else { return }
        let focus = stationFocus?.selection == selection ? stationFocus : nil
        presented = PresentedSelection(selection: selection, focus: focus, page: focus == nil ? estimatedPage : stationPage)
    }

    private func newEstimatedPage() -> StationPage? {
        guard case let .estimatedSite(id) = selection, let stations = observed.estimatedSites.point(ofSite: id)?.stations, stations.count == 1 else { return nil }
        return StationPage(target: stations[0].target)
    }

    private func estimatedOperatorsDidChange() {
        guard !isSheetExpanded else { return }
        let page = newEstimatedPage()
        guard page?.target != estimatedPage?.target else { return }
        estimatedPage = page
        present()
    }

    // Sites at one point are selected together
    private func isSelected(_ target: MapSelection) -> Bool {
        guard case let .estimatedSite(id) = target, case let .estimatedSite(selectedID) = selection else { return target == selection }
        return observed.estimatedSites.point(ofSite: selectedID)?.station(ofSite: id) != nil
    }

    private func newPage(for focus: StationFocus) -> StationPage {
        StationPage(target: .database(focus.stationID), model: StationDetailModel(
            stationID: focus.stationID,
            cached: records.stations.cachedValue(for: focus.stationID),
            locationID: focus.locationID,
            cachedLocation: records.locations.cachedValue(for: focus.locationID)
        ))
    }

    func pickCoverageCell(_ cellID: Int?) {
        observed.coverage.pickCell(cellID)
        if cellID != nil, let marker = observed.coverage.loneMarker, !isSelected(marker.selection) { select(nil) }
    }

    func arrange(_ arrangement: MapArrangement) {
        camera.arrange(arrangement)
        updateCoveredSides()
    }

    func push(_ route: AppRoute) -> Bool {
        guard panel == nil, opensPagesInSheet else { return false }
        sheetPages.path.append(route)
        if !isSheetExpanded { withAnimation(.snappy) { isSheetExpanded = true } }
        return true
    }

    private var opensPagesInSheet: Bool {
        if case .estimatedSite = selection { return true }
        return stationFocus != nil || (selection != nil && sidePanel != nil)
    }

    private func sheetContentDidChange() {
        camera.awaitSheet()
        // A closing panel slides away with the page it shows
        if !sheetPages.path.isEmpty, selection != nil || sidePanel == nil { sheetPages.path = [] }
        if selection != nil, isSheetExpanded { isSheetExpanded = false }
    }

    func summaryTapped() {
        if summary.errorMessage != nil {
            retry()
        } else if summary.layersFailed {
            if plannedEMF.error != nil { plannedEMF.retry() }
            observed.retry()
        } else {
            panel = .filters
        }
    }

    func retry() {
        lookUpCountries()
        countries.retryBandLabels()
        if errorMessage != nil { refresh() }
        loadOpenPins()
        listMode.retry()
        if microwaveLinks.errorMessage != nil { scheduleLinks(after: .zero) }
        if plannedEMF.error != nil { plannedEMF.retry() }
        observed.retry()
        loadFocusedLocation()
    }

    private func connectionChanged(isSatisfied: Bool) {
        let returned = isSatisfied && isOffline
        isOffline = !isSatisfied
        guard returned else { return }
        if hasFailedLoads { retry() } else { loadOpenPins() }
    }

    private var hasFailedLoads: Bool {
        errorMessage != nil || countries.hasFailedLoads || listMode.itemsError != nil || microwaveLinks.errorMessage != nil || plannedEMF.error != nil
            || observed.hasFailedLoads
    }

    func regionDidChange(_ region: MKCoordinateRegion, zoom: Double) {
        self.region = region
        self.zoom = zoom
        pinStore.regionDidChange(region)
        observed.regionDidChange(region, zoom: zoom)
        updateDrawnLayers()
        lookUpCountries()
        schedulePins(after: InputPause.mapMove, force: false)
        scheduleLinks(after: InputPause.mapMove)
        schedulePlannedEMF(after: InputPause.mapMove)
    }

    func followUser() {
        releaseCamera()
        controller.followUser()
    }

    func toggleTilt() {
        releaseCamera()
        controller.toggleTilt()
    }

    func trimMemory(keepsSearchBackdrop: Bool) {
        pinStore.trimCache()
        microwaveLinks.trimCache()
        plannedEMF.trimCache()
        observed.estimatedSites.trimCache()
        MarkerRenderer.shared.removeAll()
        if !keepsSearchBackdrop { controller.releaseBackdrop() }
    }

    func tearDown() {
        pathMonitor.cancel()
        pinStore.cancelAll()
        countries.cancel()
        listMode.cancel()
        flightTask?.cancel()
        focusedLocationTask?.cancel()
        microwaveLinks.cancelAll()
        plannedEMF.cancelAll()
        observed.tearDown()
        controller.tearDown()
    }

    private func refresh() {
        pinStore.forget()
        schedulePins(after: .zero, force: true)
        loadOpenPins(includingShown: true)
    }

    private func catalogDidLoad(lookupsChanged: Bool) {
        countries.catalogDidLoad()
        observed.catalogDidLoad()
        guard lookupsChanged else {
            if pinStore.isHolding { schedulePins(after: .zero, force: false) }
            return
        }
        controller.showHome(MapController.home(for: catalog.countries))
        updateCountries()
        refresh()
        microwaveLinks.catalogDidChange()
        scheduleLinks(after: .zero)
        plannedEMF.catalogDidChange()
        schedulePlannedEMF(after: .zero)
    }

    func openStation(_ stationID: Int, at locationID: Int, from origin: StationFocus.Origin) {
        setFocus(stationID, at: locationID, from: origin, band: focusMemory.band(for: stationID))
    }

    func closeStation() {
        focusMemory.close()
    }

    func selectBand(_ key: BandLabel.Key?) {
        focusMemory.pickBand(key)
    }

    private func setFocus(_ stationID: Int, at locationID: Int, from origin: StationFocus.Origin, band: BandLabel.Key?) {
        focusMemory.open(stationID, at: locationID, from: origin, band: band)
        select(.location(locationID))
        loadFocusedLocation()
    }

    private func clearFocus() {
        if focusMemory != StationFocusMemory() { focusMemory.clear() }
    }

    private func loadFocusedLocation() {
        guard let focus = stationFocus, focusMemory.location?.hasStation(focus.stationID) != true else { return }
        focusedLocationTask?.cancel()
        focusedLocationTask = Task { [weak self, records] in
            do {
                let location = try await records.location(focus.locationID, containing: focus.stationID)
                self?.focusMemory.didLoad(location)
            } catch is CancellationError {
                return
            } catch {
                Logger.map.error("Focused location not loaded: \(error.localizedDescription)")
            }
        }
    }

    private func focus(on coordinate: CLLocationCoordinate2D, framing: MapFraming, select target: MapSelection?, station stationID: Int? = nil, marksPoint: Bool, after delay: Duration) {
        let band = stationID.flatMap { focusMemory.band(for: $0) }
        observed.coverage.showAllCells()
        camera.forgetTarget()
        if let target {
            exitList()
            if let source = target.source { shared.main.source = source }
        }
        select(nil)
        searchPoint = marksPoint ? coordinate : nil
        flightTask?.cancel()
        flightTask = Task { [weak self] in
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard let self, !Task.isCancelled else { return }
            await controller.fly(to: coordinate, framing: framing, under: target == nil && !isUnderSearchResults ? .uncovered : camera.expectedCover)
            guard let target, !Task.isCancelled else { return }
            if let stationID, case let .location(locationID) = target {
                setFocus(stationID, at: locationID, from: .search, band: band)
            } else {
                select(target)
            }
        }
    }

    private func showMatches(of query: String) {
        observed.coverage.showAllCells()
        exitList()
        shared.main.query = query
        searchPoint = nil
    }

    func startMeasuring(at coordinate: CLLocationCoordinate2D? = nil) {
        flightTask?.cancel()
        releaseCamera()
        select(nil)
        if sidePanel != nil, panel != nil { panel = nil }
        searchPoint = nil
        // The crosshair moves with the covered sides, so they change before it is read
        coverSides(isMeasuring: true)
        measure.start(at: coordinate ?? controller.crosshairCoordinate)
    }

    private func mainFiltersDidChange(from old: MapFilters) {
        guard listMode.shown == nil else { return }
        activeFiltersDidChange(from: old)
    }

    private func activeFiltersDidChange(from old: MapFilters) {
        guard filters != old else { return }
        observed.filtersDidChange(filters)
        updateEffectiveSource()
        schedulePins(after: .zero, force: true)
        loadOpenPins()
        if filters.recentCutoff != old.recentCutoff { scheduleLinks(after: .zero) }
        if filters.operatorIDs != old.operatorIDs { schedulePlannedEMF(after: .zero) }
    }

    private func updateEffectiveSource() {
        let source: MapFilters.Source = filters.source == .register && supportsRegister ? .register : .database
        guard source != effectiveSource else { return }
        effectiveSource = source
        clearFocus()
        if let selected = selection?.source, selected != source { select(nil) }
    }

    private func updateDrawnLayers() {
        let drawn = visibleLayers.filter { $0.isDrawn(at: zoom, with: layerPreferences) }
        if drawn != drawnLayers { drawnLayers = drawn }
    }

    private func showList(_ shown: UserList, coordinates known: [CLLocationCoordinate2D]?, after delay: Duration) {
        observed.coverage.showAllCells()
        select(nil)
        searchPoint = nil
        let old = filters
        listMode.show(shown)
        listDidSwitch(from: old)
        listMode.frame(shown, coordinates: MapListMode.KnownCoordinates(known), after: delay) { [weak self] in self?.camera.fitList($0) }
    }

    func exitList() {
        let old = filters
        guard listMode.exit() else { return }
        select(nil)
        listDidSwitch(from: old)
    }

    private func listDidSwitch(from old: MapFilters) {
        observed.filtersDidChange(filters)
        updateEffectiveSource()
        schedulePins(after: .zero, force: true)
        loadOpenPins()
        scheduleLinks(after: .zero)
        if filters.operatorIDs != old.operatorIDs { schedulePlannedEMF(after: .zero) }
    }

    private func reloadList() {
        guard let id = listMode.shown?.id else { return }
        listMode.reloadItems()
        reloadListPins(id)
    }

    private func listItemsDidChange(_ id: String) {
        if listMode.itemsDidChange(id) { reloadListPins(id) }
    }

    private func listWasDeleted(_ id: String) {
        if listMode.shown?.id == id { exitList() }
    }

    private func reloadListPins(_ id: String) {
        refresh()
        microwaveLinks.invalidateList(id)
        scheduleLinks(after: .zero)
    }

    private var loadsStations: Bool {
        showsStations || listMode.shown != nil || !filters.query.isEmpty
    }

    private var openPinIDs: [MapSelection] {
        var ids = selection.map { [$0] } ?? []
        if case let .station(_, locationID) = observed.coverage.shownPlace, !ids.contains(.location(locationID)) {
            ids.append(.location(locationID))
        }
        return ids
    }

    private func openStationsDidChange() {
        guard !loadsStations else { return }
        hideOtherStations()
        loadOpenPins()
    }

    private func hideOtherStations() {
        pinStore.showOnly(openPinIDs)
    }

    private func loadOpenPins(includingShown: Bool = false) {
        pinStore.loadOpen(loadsStations ? [] : openPinIDs, includingShown: includingShown)
    }

    private func schedulePins(after delay: Duration, force: Bool) {
        guard loadsStations else {
            hideOtherStations()
            return
        }
        guard let region else { return }
        if isSourceUndecided {
            pinStore.hold()
            if !countries.isLookupPending { lookUpCountries() }
            return
        }
        pinStore.load(pinsQuery, in: region, zoom: zoom, after: delay, force: force)
    }

    private var pinsQuery: MapPinsQuery? {
        var shown = filters
        shown.source = effectiveSource
        guard let bandIDs = shown.bandIDs(from: catalog.bands) else { return nil }
        return MapPinsQuery(listID: listMode.shown?.id, limit: layerPreferences.stationsLimit, filters: shown, bandIDs: bandIDs, sectors: drawnLayers.contains(.azimuths))
    }

    private func scheduleLinks(after delay: Duration) {
        microwaveLinks.update(linksRequest, after: delay)
    }

    private var linksRequest: MicrowaveLinkStore.Request? {
        guard drawnLayers.contains(.microwaveLinks), let region else { return nil }
        let query = MicrowaveLinkStore.Query(listID: listMode.shown?.id, licenseeIDs: licenseeIDs, createdAfter: filters.recentCutoff, limit: layerPreferences.microwaveLinksLimit)
        return MicrowaveLinkStore.Request(visible: BBox(region: region), query: query)
    }

    private func schedulePlannedEMF(after delay: Duration) {
        guard isShowing(.plannedEMF), MapLayer.plannedEMF.isAvailable(in: countriesInView) else {
            plannedEMF.clear()
            return
        }
        guard drawnLayers.contains(.plannedEMF), !countriesInView.isEmpty, let region, let operatorIDs = plannedEMFOperatorIDs else {
            plannedEMF.hold()
            return
        }
        plannedEMF.update(PlannedEMFStore.Request(visible: BBox(region: region), operatorIDs: operatorIDs), after: delay)
    }

    private var plannedEMFOperatorIDs: Set<Int>? {
        let picked = filters.operatorIDs
        guard !picked.isEmpty else { return [] }
        guard catalog.isLoaded else { return nil }
        return picked.filter { catalog.country(catalog.operatorInfo($0)?.countryCode)?.hasEMFReports == true }
    }

    private func lookUpCountries() {
        guard let region else { return }
        countries.lookUp(region)
        updateCountries()
    }

    private func countriesDidAnswer() {
        let previousSource = effectiveSource
        updateCountries()
        if pinStore.isHolding || effectiveSource != previousSource {
            schedulePins(after: .zero, force: false)
        }
    }

    private func updateCountries() {
        if countries.update(in: region, pins: pins) { schedulePlannedEMF(after: InputPause.mapMove) }
        updateEffectiveSource()
    }

    private var isSourceUndecided: Bool {
        filters.source == .register && !supportsRegister && !countries.knowsRegisterCoverage(of: region)
    }
}
