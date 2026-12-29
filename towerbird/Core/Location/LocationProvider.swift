import CoreLocation
import os
import Observation

@MainActor
@Observable
final class LocationProvider: NSObject, @preconcurrency CLLocationManagerDelegate {
    private(set) var location: CLLocation?
    private(set) var authorization: CLAuthorizationStatus
    private(set) var hasGivenUpWaiting = false

    @ObservationIgnored private let manager: CLLocationManager
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var session: CLServiceSession?
    @ObservationIgnored private var resumesOnActive = false
    @ObservationIgnored private var firstFixWait: Task<Void, Never>?

    private static let firstFixTimeout: Duration = .seconds(15)
    private static let minimumMove: CLLocationDistance = 25

    override init() {
        let manager = CLLocationManager()
        self.manager = manager
        authorization = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    var coordinate: CLLocationCoordinate2D? { location?.coordinate }

    var isDenied: Bool { [.denied, .restricted].contains(authorization) }

    var isGranted: Bool { [.authorizedWhenInUse, .authorizedAlways].contains(authorization) }

    var isUnavailable: Bool { isDenied || (hasGivenUpWaiting && location == nil) }

    func start() {
        resumesOnActive = false
        guard task == nil else { return }
        waitForFirstFix()
        session = CLServiceSession(authorization: .whenInUse)
        task = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.default) {
                    guard let self else { return }
                    if let location = update.location {
                        self.accept(location)
                    }
                }
            } catch {
                Logger.location.error("Location updates ended: \(error.localizedDescription)")
            }
            if !Task.isCancelled { self?.task = nil }
        }
    }

    func stop() {
        resumesOnActive = false
        firstFixWait?.cancel()
        firstFixWait = nil
        task?.cancel()
        task = nil
        session?.invalidate()
        session = nil
    }

    var isActive: Bool { task != nil }

    func pause() {
        let resumes = resumesOnActive || isActive
        stop()
        resumesOnActive = resumes
    }

    func resumeIfNeeded() {
        if resumesOnActive { start() }
    }

    private func waitForFirstFix() {
        if hasGivenUpWaiting { hasGivenUpWaiting = false }
        firstFixWait?.cancel()
        firstFixWait = Task { [weak self] in
            try? await Task.sleep(for: Self.firstFixTimeout)
            guard !Task.isCancelled else { return }
            self?.hasGivenUpWaiting = true
        }
    }

    func distance(to coordinate: CLLocationCoordinate2D) -> CLLocationDistance? {
        location?.distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if authorization != status { authorization = status }
    }

    private func accept(_ new: CLLocation) {
        firstFixWait?.cancel()
        firstFixWait = nil
        if hasGivenUpWaiting { hasGivenUpWaiting = false }
        if let current = location, current.distance(from: new) < Self.minimumMove, new.horizontalAccuracy >= current.horizontalAccuracy {
            return
        }
        location = new
    }
}
