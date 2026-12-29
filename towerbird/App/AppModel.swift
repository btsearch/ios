import AuthenticationServices
import Observation
import SwiftUI

@MainActor
@Observable
final class AppModel {
    let server: Server
    let service: TowerbirdService
    let records: RecordCache
    let auth: AuthManager
    let notifications: NotificationsStore
    let catalog: Catalog
    let location: LocationProvider
    let mapStore: MapStore
    let search: SearchFieldModel
    let mapSearch: MapSearchModel
    let stations: StationsModel
    let lists: ListsStore
    let moderation: ModerationStore
    let images: ImagePipeline

    var selectedTab: AppTab = .map
    private(set) var keepsLiveMapInSearch = false
    let window = WindowLayoutKeeper()
    let mapPages = PageStack()
    let stationsPages = PageStack()
    let listsPages = PageStack()
    let searchPages = PageStack()
    let you = YouNavigation()

    private static let tabSwitchDelay = Duration.milliseconds(250)

    init(server: Server = .lastActive) {
        let tokens = TokenStore(server: server)
        images = ImagePipeline(tokens: tokens)
        let api = APIClient(tokens: tokens, server: server)
        let service = TowerbirdService(api: api)
        let auth = AuthManager(tokens: tokens, api: api, server: server)
        let catalog = Catalog(server: server, service: service, auth: auth)
        let records = RecordCache(service: service, auth: auth, catalog: catalog)
        self.server = server
        self.service = service
        self.auth = auth
        self.catalog = catalog
        self.records = records
        notifications = NotificationsStore(service: service, auth: auth)
        moderation = ModerationStore(service: service, auth: auth)
        let location = LocationProvider()
        self.location = location
        let lists = ListsStore(service: service, records: records, auth: auth)
        self.lists = lists
        let filters = SharedFilterState()
        let mapStore = MapStore(service: service, catalog: catalog, records: records, server: server, filters: filters, lists: lists, auth: auth)
        self.mapStore = mapStore
        let search = SearchFieldModel(server: server) { mapStore.effectiveSource }
        self.search = search
        mapSearch = MapSearchModel(field: search, catalog: catalog, service: service) { mapStore.controller.region }
        stations = StationsModel(server: server, service: service, catalog: catalog, location: location, filters: filters)
        auth.observeAccount { [weak self] change in
            if change == .signedOut { self?.listsPages.path = [] }
        }
        auth.observeAccountSwitch { [weak self] in self?.listsPages.path = [] }
    }

    func start() async {
        notifications.startPolling()
        async let me: Void = auth.refreshMe()
        await catalog.load()
        await me
    }

    func scenePhaseChanged(to phase: ScenePhase) {
        switch phase {
        case .active:
            location.resumeIfNeeded()
            notifications.startPolling()
            Task { await catalog.load() }
        case .background:
            notifications.stopPolling()
            location.pause()
        default:
            break
        }
    }

    // Beside a panel there's room for the live map, otherwise search shows a picture of it
    var hasLiveSearch: Bool { search.surface == .map && window.map.container != .bottomSheet }
    var showsSearchOverMap: Bool { mapTab == .search && searchPages.path.isEmpty }
    var mapTab: AppTab { selectedTab == .search && hasLiveSearch ? .search : .map }
    var isMapVisible: Bool { showsSearchOverMap || (selectedTab == .map && mapPages.path.isEmpty) }
    var showsMapSelection: Bool { isMapVisible && mapStore.selection != nil && mapStore.panel == nil }
    var showsMapPanel: Bool { isMapVisible && (mapStore.selection != nil || mapStore.panel != nil) }

    func showOnMap(_ request: MapRequest) {
        guard request.isAnswerable else { return }
        if isMapVisible, mapStore.showBesidePanel(request) { return }
        let delay = selectedTab == .map || showsSearchOverMap ? Duration.zero : Self.tabSwitchDelay
        if !isMapVisible || (selectedTab == .search && request.needsWholeMap) { returnToMap() }
        mapStore.show(request, after: delay)
    }

    func select(_ tab: AppTab) {
        if tab == .search, selectedTab != .search {
            if selectedTab == .map { mapStore.controller.captureBackdrop() }
            search.surface = selectedTab == .stations ? .stations : .map
            keepsLiveMapInSearch = hasLiveSearch
            if hasLiveSearch { mapStore.closeEverything() }
        }
        selectedTab = tab
    }

    // When the window gets too narrow for both, what's open over the map moves to the Map tab
    func liveSearchDidChange() {
        guard selectedTab == .search, search.surface == .map else { return }
        if hasLiveSearch {
            keepsLiveMapInSearch = true
            mapStore.closeEverything()
        } else if mapStore.selection != nil || mapStore.panel != nil {
            returnToMap()
        }
    }

    private func returnToMap() {
        mapPages.path = []
        selectedTab = .map
    }

    func openServerSettings() {
        you.openServerSettings()
        selectedTab = .you
    }

    func showMySubmissions() {
        you.openMySubmissions()
        selectedTab = .you
    }

    func push(_ route: AppRoute) {
        if isMapVisible, mapStore.push(route) { return }
        shownPages.path.append(route)
    }

    private var shownPages: PageStack {
        switch selectedTab {
        case .map: mapPages
        case .stations: stationsPages
        case .lists: listsPages
        case .you: you.pages
        case .search: searchPages
        }
    }

    func offers(_ feature: SiteFeature) -> Bool {
        catalog.settings?.offers(feature, signedIn: auth.isSignedIn) ?? true
    }

    func isTurnedOff(_ feature: SiteFeature) -> Bool {
        catalog.settings?.offers(feature, signedIn: true) == false
    }

    func signIn(using session: WebAuthenticationSession) async -> String? {
        await auth.signIn { url in
            try await session.authenticate(using: url, callbackURLScheme: OAuthConfig.callbackScheme, preferredBrowserSession: .shared)
        }
    }

    func tearDown() {
        notifications.stopPolling()
        location.pause()
        mapStore.tearDown()
    }

    func trimMemory() {
        Task { await images.removeAll() }
        mapStore.trimMemory(keepsSearchBackdrop: selectedTab == .search)
        records.removeAll()
    }
}
