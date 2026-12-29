import Foundation

enum OptionalScopes: CaseIterable {
    case observations, reporting

    var names: [String] {
        switch self {
        case .observations: OAuthConfig.observationScopes
        case .reporting: OAuthConfig.reportingScopes
        }
    }

    fileprivate var refusalSetting: ServerStorage.Setting {
        switch self {
        case .observations: .refusedObservationScopes
        case .reporting: .refusedReportingScopes
        }
    }
}

struct SignInScopes {
    let server: Server

    var optional: [OptionalScopes] { OptionalScopes.allCases.filter(asks) }

    var attempts: [[OptionalScopes]] {
        switch optional.count {
        case 0: [[]]
        case 1: [optional, []]
        default: [optional] + optional.map { [$0] } + [[]]
        }
    }

    func asks(for scopes: OptionalScopes) -> Bool {
        UserDefaults.standard.string(forKey: key(scopes)) != refusal
    }

    func noteRefused(_ refused: [OptionalScopes]) {
        for scopes in refused { UserDefaults.standard.set(refusal, forKey: key(scopes)) }
    }

    func forgetRefusals() {
        for scopes in OptionalScopes.allCases { UserDefaults.standard.removeObject(forKey: key(scopes)) }
    }

    private var refusal: String { server.oauthClientID + " " + Bundle.main.versionAndBuild }

    private func key(_ scopes: OptionalScopes) -> String { server.storage.key(scopes.refusalSetting) }
}
