import Foundation
import Observation

@MainActor
@Observable
final class ObservedLayers {
    static let measurementsOffNote: LocalizedStringResource = "Measurements are off for now."
    static let ownDataUnavailableNote: LocalizedStringResource = "Your own measurements aren't available right now. Switch a layer off and on to retry."
    static let privateCountriesNote: LocalizedStringResource = "The countries on the map don't share measurements publicly."

    private(set) var preferences: ObservedPreferences {
        didSet { if preferences != oldValue { savePreferences(preferences) } }
    }
    private(set) var trailsNetworkID: Int?
    private(set) var isOwnDataRefused = false
    private(set) var coverage: CoverageChoice? {
        didSet {
            guard coverage != oldValue else { return }
            CoverageChoice.save(coverage, forKey: coverageKey)
            onCoverageChange?()
        }
    }

    @ObservationIgnored var onCoverageChange: (() -> Void)?
    @ObservationIgnored var lacksToken: () -> Bool = { false }

    @ObservationIgnored private let catalog: Catalog
    @ObservationIgnored private let auth: AuthManager
    @ObservationIgnored private let networkKey: String
    @ObservationIgnored private let coverageKey: String
    @ObservationIgnored private let signIn: SignInScopes
    @ObservationIgnored private let savePreferences: (ObservedPreferences) -> Void

    init(
        catalog: Catalog,
        server: Server,
        auth: AuthManager,
        preferences: ObservedPreferences = .load(),
        savePreferences: @escaping (ObservedPreferences) -> Void = { $0.save() }
    ) {
        self.catalog = catalog
        self.auth = auth
        self.preferences = preferences
        self.savePreferences = savePreferences
        signIn = SignInScopes(server: server)
        networkKey = server.storage.key(.trailsNetwork)
        trailsNetworkID = UserDefaults.standard.object(forKey: networkKey) as? Int
        coverageKey = server.storage.key(.coverage)
        coverage = CoverageChoice.load(forKey: coverageKey)
    }

    var observations: ObservationsState { catalog.observations }

    var ownData: OwnDataAccess {
        OwnDataAccess(observationsOn: observations == .on, isSignedIn: auth.isSignedIn, holdsScope: auth.holdsObservationScope, isRefused: isOwnDataRefused, signIn: signIn)
    }

    var offersOwnData: Bool { ownData.isOffered }
    var isOwnDataAvailable: Bool { ownData.isAvailable }
    var areOwnTilesAvailable: Bool { isOwnDataAvailable && !lacksToken() }
    var isMyTrailsOn: Bool { preferences.showsMyTrails && areOwnTilesAvailable }
    var shownCoverage: CoverageChoice? { coverage?.place.isMine == true && lacksToken() ? nil : coverage }

    var showsRefusedNote: Bool {
        guard observations == .on, offersOwnData else { return false }
        let wantsOwnTrails = preferences.showsTrails && preferences.showsMyTrails
        if isOwnDataRefused { return wantsOwnTrails || preferences.showsEstimatedSites }
        return lacksToken() && (wantsOwnTrails || coverage?.place.isMine == true)
    }

    var asksToSignInAgain: Bool {
        (preferences.showsTrails || preferences.showsEstimatedSites) && ownData.asksToSignInAgain
    }

    func setTrailsShown(_ shown: Bool) {
        preferences.showsTrails = shown
        if shown {
            isOwnDataRefused = false
            hideCoverage()
        }
    }

    func setMyTrailsShown(_ shown: Bool) {
        preferences.showsMyTrails = shown
        if shown { isOwnDataRefused = false }
    }

    func setEstimatedSitesShown(_ shown: Bool) {
        preferences.showsEstimatedSites = shown
        if shown {
            isOwnDataRefused = false
        } else if coverage?.place.siteID != nil {
            hideCoverage()
        }
    }

    func ownDataWasRefused() {
        if !isOwnDataRefused { isOwnDataRefused = true }
        hideOwnCoverage()
    }

    func accountDidChange() {
        if isOwnDataRefused { isOwnDataRefused = false }
        hideOwnCoverage()
    }

    func showCoverage(_ choice: CoverageChoice) {
        coverage = choice
    }

    func changeCoverage(_ change: (inout CoverageChoice) -> Void) {
        guard var choice = coverage else { return }
        change(&choice)
        coverage = choice
    }

    func hideCoverage() {
        if coverage != nil { coverage = nil }
    }

    func pickTrailsNetwork(_ operatorID: Int) {
        guard trailsNetworkID != operatorID else { return }
        trailsNetworkID = operatorID
        UserDefaults.standard.set(operatorID, forKey: networkKey)
    }

    private func hideOwnCoverage() {
        if coverage?.place.isMine == true { coverage = nil }
    }
}
