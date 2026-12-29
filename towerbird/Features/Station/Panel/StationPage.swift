import Observation

@MainActor
@Observable
final class StationPage {
    let target: StationTarget
    private(set) var shown: StationTarget
    var source: StationSource
    private var switchedFrom: StationTarget?
    private let commentID: Comment.ID?

    @ObservationIgnored private var databaseModels: [Int: StationDetailModel] = [:]
    @ObservationIgnored private var registerModels: [Int: RegisterSiteModel] = [:]
    @ObservationIgnored private var estimatedModels: [Int: EstimatedStationModel] = [:]

    init(target: StationTarget, model: StationDetailModel? = nil, commentID: Comment.ID? = nil) {
        self.commentID = commentID
        self.target = target
        shown = target
        source = target.source
        if let model { databaseModels[model.stationID] = model }
    }

    var counterpart: StationTarget? {
        switch shown {
        case let .database(id): database(id, cached: nil).counterpart(switchedFrom: switchedFrom)
        case let .register(id): register(id, cached: nil).counterpart(switchedFrom: switchedFrom)
        case .estimated: nil
        }
    }

    func startOver() {
        databaseModels = databaseModels.filter { $0.key == target.stationID }
        registerModels = registerModels.filter { $0.key == target.officialSiteID }
        estimatedModels = estimatedModels.filter { $0.key == target.estimatedSiteID }
        databaseModels.values.forEach { $0.startOver() }
        registerModels.values.forEach { $0.scroll.startOver() }
        estimatedModels.values.forEach { $0.startOver() }
        shown = target
        source = target.source
        switchedFrom = nil
    }

    func forgetScroll() {
        databaseModels.values.forEach { $0.scroll.startOver() }
        registerModels.values.forEach { $0.scroll.startOver() }
        estimatedModels.values.forEach { $0.scroll.startOver() }
    }

    func show(_ target: StationTarget) {
        switch target {
        case let .database(id): databaseModels[id]?.startOver()
        case let .register(id): registerModels[id]?.scroll.startOver()
        case let .estimated(id): estimatedModels[id]?.startOver()
        }
        switchedFrom = shown
        shown = target
    }

    func database(_ id: Int, cached: Station?) -> StationDetailModel {
        if let model = databaseModels[id] { return model }
        let model = StationDetailModel(stationID: id, cached: cached, mentionedComment: id == target.stationID ? commentID : nil)
        databaseModels[id] = model
        return model
    }

    func register(_ id: Int, cached: OfficialSite?) -> RegisterSiteModel {
        if let model = registerModels[id] { return model }
        let model = RegisterSiteModel(siteID: id, cached: cached)
        registerModels[id] = model
        return model
    }

    func estimated(_ id: Int, cached: @autoclosure () -> EstimatedPoint?) -> EstimatedStationModel {
        if let model = estimatedModels[id] { return model }
        let model = EstimatedStationModel(siteID: id, cached: cached())
        estimatedModels[id] = model
        return model
    }
}
