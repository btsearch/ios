import Foundation
import MapLibre

struct MapTileFailure: Sendable {
    let url: URL
    let status: Int?
    let sentAuthorization: String?
}

enum MapNetwork {
    static let userAgent = "\(APIClient.userAgent) (+\(Server.official.webURL.absoluteString))"

    private static let delegate = NetworkDelegate()

    static let ownTiles = OwnTilesAuthorization()

    private static let installation: Void = {
        MLNNetworkConfiguration.sharedManager.delegate = delegate
    }()

    static let tileFailed = Notification.Name("MapNetwork.tileFailed")
    private static let failureKey = "failure"

    static func install() {
        _ = installation
    }

    static func failure(in note: Notification) -> MapTileFailure? {
        note.userInfo?[failureKey] as? MapTileFailure
    }

    static func isFailure(_ response: MLNNetworkResponse) -> Bool {
        if let error = response.error as? URLError { return error.code != .cancelled }
        if response.error != nil { return true }
        guard let status = (response.response as? HTTPURLResponse)?.statusCode else { return false }
        return status >= 400
    }

    fileprivate static func report(_ failure: MapTileFailure) {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: tileFailed, object: nil, userInfo: [failureKey: failure])
        }
    }
}

private final class NetworkDelegate: NSObject, MLNNetworkConfigurationDelegate, Sendable {
    func willSend(_ request: NSMutableURLRequest) -> NSMutableURLRequest {
        request.setValue(MapNetwork.userAgent, forHTTPHeaderField: "User-Agent")
        if let url = request.url, let authorization = MapNetwork.ownTiles.authorize(url) {
            request.setValue(authorization, forHTTPHeaderField: "Authorization")
        }
        return request
    }

    @objc(didReceiveResponse:)
    func didReceive(_ response: MLNNetworkResponse) -> MLNNetworkResponse {
        guard let url = response.response?.url ?? (response.error as? URLError)?.failingURL else { return response }
        let sent = MapNetwork.ownTiles.takeSent(for: url)
        guard MapNetwork.isFailure(response), ObservedTiles.isObserved(url) else { return response }
        MapNetwork.report(MapTileFailure(url: url, status: (response.response as? HTTPURLResponse)?.statusCode, sentAuthorization: sent))
        return response
    }
}
