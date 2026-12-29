import Foundation
import Observation

@MainActor
@Observable
final class StationDetailModel: StationPanelModel {
    let stationID: Int
    let following: StationFollowing
    let emfReports: EMFReports
    let commentDraft = CommentDraft()
    let contentActions = ContentActions()
    let scroll = StationScroll()
    private let locationID: Int?

    private static let highlightTime: Duration = .seconds(2)

    private(set) var station: LoadState<Station>
    private(set) var location: LoadState<Location>
    private(set) var isSeeded: Bool
    private(set) var linkedSites: [OfficialSite] = []
    private(set) var neighbours: [Station] = []
    private(set) var photos: LoadState<[Photo]> = .loading
    private(set) var comments: LoadState<[Comment]>?
    var actionError: String?

    var tab = StationTab.details {
        didSet {
            if tab != oldValue { collapsedGroups = [] }
            if tab != .comments { mentionedComment = nil }
        }
    }
    var collapsedGroups: Set<CellGroup.Key> = []
    var openedCell: Cell?
    var openedPhoto: Int?
    var openedCommentPhoto: OpenedCommentPhoto?
    private(set) var mentionedComment: Comment.ID?
    private(set) var highlightedComment: Comment.ID?
    var editor: EditorSession?

    @ObservationIgnored private var hasNeighbours = false
    @ObservationIgnored private var hasLinkedSites = false
    @ObservationIgnored private var commentsRequest = 0
    @ObservationIgnored private var commentsRevision: ModerationStore.Revision?
    @ObservationIgnored private var wantedCommentsRevision = ModerationStore.Revision()

    init(stationID: Int, cached: Station?, locationID: Int? = nil, cachedLocation: Location? = nil, mentionedComment: Comment.ID? = nil) {
        self.stationID = stationID
        self.mentionedComment = mentionedComment
        if mentionedComment != nil { tab = .comments }
        self.locationID = locationID
        following = StationFollowing(target: .database(stationID))
        emfReports = EMFReports(target: .database(stationID))
        let shownLocation = cachedLocation?.hasStation(stationID) == true ? cachedLocation : nil
        location = shownLocation.map { .loaded($0) } ?? .loading
        let seeded = cached == nil ? shownLocation?.placedStation(stationID) : nil
        station = (cached ?? seeded).map { .loaded($0) } ?? .loading
        isSeeded = seeded != nil
        if let stations = shownLocation?.stations {
            neighbours = stations
            hasNeighbours = true
        }
    }

    var record: LoadState<Station> { station }

    func startOver() {
        tab = .details
        collapsedGroups = []
        scroll.startOver()
    }

    func registerName(catalog: Catalog) -> String {
        guard let station = station.value else { return catalog.sharedRegisterName }
        return catalog.registerName(of: station, linkedSite: linkedSites.first)
    }

    func counterpart(switchedFrom: StationTarget?) -> StationTarget? {
        let linked = linkedSites.map(\.id)
        if let siteID = switchedFrom?.officialSiteID, linked.isEmpty || linked.contains(siteID) { return .register(siteID) }
        return linked.first.map(StationTarget.register)
    }

    func loadLocation(records: RecordCache) async {
        guard let locationID else { return }
        if let cached = records.locations.cachedValue(for: locationID), cached.hasStation(stationID) {
            adopt(cached)
            return
        }
        if location.value?.id != locationID { location = .loading }
        guard let result = await LoadState<Location>.result(of: { try await records.location(locationID, containing: stationID) }) else { return }
        location = location.settled(by: result)
        guard let loaded = location.value else { return }
        adopt(loaded)
    }

    private func adopt(_ loaded: Location) {
        location = .loaded(loaded)
        if !hasNeighbours, let stations = loaded.stations {
            neighbours = stations
            hasNeighbours = true
        }
        guard station.value == nil, let seeded = loaded.placedStation(stationID) else { return }
        station = .loaded(seeded)
        isSeeded = true
    }

    func load(service: TowerbirdService, catalog: Catalog, records: RecordCache) async {
        async let photos: Void = loadPhotos(service: service, refresh: false)
        await loadStation(service: service, catalog: catalog, records: records, refresh: false)
        await photos
    }

    func reload(service: TowerbirdService, catalog: Catalog, records: RecordCache, signedIn: Bool) async {
        async let photos: Void = loadPhotos(service: service, refresh: true)
        async let account: Void = following.refresh(service: service, signedIn: signedIn)
        async let comments: Void = reloadComments(service: service)
        await loadStation(service: service, catalog: catalog, records: records, refresh: true)
        await photos
        await account
        await comments
    }

    private func loadStation(service: TowerbirdService, catalog: Catalog, records: RecordCache, refresh: Bool) async {
        if station.value == nil || isSeeded || refresh {
            if refresh { records.stations.remove(stationID) }
            station = station.retrying
            guard let result = await LoadState<Station>.result(of: { try await records.stations.value(for: stationID) }) else { return }
            if case let .failure(error) = result, station.value != nil, !isSeeded { actionError = error.localizedDescription }
            if case .success = result { isSeeded = false }
            station = station.settled(by: result)
        }
        guard let loaded = station.value else { return }
        let capabilities = catalog.capabilities(of: loaded)
        async let neighbours: Void = loadNeighbours(records: records, locationID: loaded.locationId, refresh: refresh)
        async let linkedSites: Void = loadLinkedSites(service: service, readsRegister: capabilities.readsRegister, records: records, catalog: catalog, refresh: refresh)
        await emfReports.refresh(isShown: capabilities.showsEMFReports, force: refresh, service: service)
        await neighbours
        await linkedSites
    }

    private func loadLinkedSites(service: TowerbirdService, readsRegister: Bool, records: RecordCache, catalog: Catalog, refresh: Bool) async {
        guard refresh || !hasLinkedSites else { return }
        guard readsRegister else {
            linkedSites = []
            hasLinkedSites = true
            return
        }
        do {
            let sites = try await service.linkedOfficialSites(stationID: stationID)
            for site in sites { records.store(site) }
            linkedSites = catalog.sortedByBrand(sites)
            hasLinkedSites = true
        } catch is CancellationError {
            return
        } catch {
            if refresh { actionError = error.localizedDescription }
        }
    }

    private func loadNeighbours(records: RecordCache, locationID: Int?, refresh: Bool) async {
        guard refresh || !hasNeighbours else { return }
        guard let locationID else {
            neighbours = []
            hasNeighbours = true
            return
        }
        if refresh { records.locations.remove(locationID) }
        do {
            neighbours = try await records.location(locationID, containing: stationID).stations ?? []
            hasNeighbours = true
        } catch is CancellationError {
            return
        } catch {
            if refresh { actionError = error.localizedDescription }
        }
    }

    func loadPhotos(service: TowerbirdService, refresh: Bool) async {
        guard refresh || photos.value == nil else { return }
        photos = photos.retrying
        guard let result = await LoadState<[Photo]>.result(of: { try await service.photos(stationID: stationID) }) else { return }
        photos = photos.settled(by: result)
    }

    func loadComments(service: TowerbirdService, revision: ModerationStore.Revision) async {
        wantedCommentsRevision = revision
        guard comments?.value == nil || commentsRevision != revision else { return }
        await fetchComments(service: service)
    }

    private func reloadComments(service: TowerbirdService) async {
        guard comments != nil else { return }
        await fetchComments(service: service)
    }

    private func fetchComments(service: TowerbirdService) async {
        commentsRequest += 1
        let request = commentsRequest
        let revision = wantedCommentsRevision
        comments = (comments ?? .loading).retrying
        guard let result = await LoadState<[Comment]>.result(of: { try await service.comments(stationID: stationID) }), request == commentsRequest else { return }
        let isSameAccount = commentsRevision?.account == revision.account
        comments = (isSameAccount ? comments ?? .loading : .loading).settled(by: result)
        if case .success = result { commentsRevision = revision }
    }

    var commentToReveal: Comment.ID? { comments?.value == nil ? nil : mentionedComment }

    func highlightMention() async {
        highlightedComment = mentionedComment
        mentionedComment = nil
        try? await Task.sleep(for: Self.highlightTime)
        highlightedComment = nil
    }

    func postComment(service: TowerbirdService) async -> Bool {
        let stationID = stationID
        return await commentDraft.post { text, jpegPhotos, idempotencyKey in
            do {
                let comment = try await service.postComment(stationID: stationID, content: text, jpegPhotos: jpegPhotos, idempotencyKey: idempotencyKey)
                if comments?.value == nil { await fetchComments(service: service) }
                if let listed = comments?.value {
                    // After a retry, a refresh may have listed this comment already
                    comments = .loaded([comment] + listed.filter { $0.id != comment.id })
                }
                return comment
            } catch {
                actionError = error.localizedDescription
                return nil
            }
        }
    }
}

private extension Location {
    func placedStation(_ stationID: Int) -> Station? {
        guard var station = stations?.first(where: { $0.id == stationID }) else { return nil }
        station.locationId = station.locationId ?? id
        station.location = self
        return station
    }
}
