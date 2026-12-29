import CoreLocation
import Foundation
import Observation

@MainActor
@Observable
final class TerrainModel {
    struct Request: Hashable {
        let latitude: Double
        let longitude: Double
        let height: Double
        let antennaKey: String?
        let attempt: Int
    }

    struct Calculation {
        let request: Request
        var profile: TerrainProfile?
        var errorMessage: String?
        var isAbandoned = false
    }

    let target: StationTarget
    private(set) var calculation: Calculation?
    private(set) var candidates: [TerrainAntenna] = []

    private static let maxPolls = 80
    private static let quickPolls = 10
    private static let quickPollInterval: Duration = .milliseconds(800)
    private static let slowPollInterval: Duration = .milliseconds(1500)

    init(target: StationTarget) {
        self.target = target
    }

    func current(for request: Request?) -> Calculation? {
        guard let calculation, calculation.request == request else { return nil }
        return calculation
    }

    func calculate(_ request: Request, service: TowerbirdService) async {
        do {
            try await Task.sleep(for: InputPause.typing)
            let created = try await service.createTerrainProfile(
                for: target,
                receiver: CLLocationCoordinate2D(latitude: request.latitude, longitude: request.longitude),
                heightMeters: request.height,
                antennaKey: request.antennaKey
            )
            guard !Task.isCancelled else { return }
            var latest = created.value
            var retryAfter = created.retryAfter
            show(latest, for: request)
            var polls = 0
            while !latest.isFinished, polls < Self.maxPolls {
                let delay: Duration = retryAfter.map { Duration.seconds($0) } ?? (polls < Self.quickPolls ? Self.quickPollInterval : Self.slowPollInterval)
                try await Task.sleep(for: delay)
                let polled = try await service.terrainProfile(latest.id)
                guard !Task.isCancelled else { return }
                latest = polled.value
                retryAfter = polled.retryAfter
                show(latest, for: request)
                polls += 1
            }
            if latest.hasNoOutcome {
                calculation = Calculation(request: request, profile: latest, isAbandoned: true)
            }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            calculation = Calculation(request: request, errorMessage: error.localizedDescription)
        }
    }

    private func show(_ profile: TerrainProfile, for request: Request) {
        calculation = Calculation(request: request, profile: profile)
        if let list = profile.candidates, !list.isEmpty { candidates = list }
    }
}
