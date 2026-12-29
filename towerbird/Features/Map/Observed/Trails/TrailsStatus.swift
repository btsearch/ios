enum TrailsStatus: Equatable, Sendable {
    case shown, noneHere, failed
}

enum TrailsCheck: Equatable {
    case keep, cancel, schedule
}

@MainActor
final class TrailsStatusTracker {
    private let report: (TrailsStatus) -> Void
    private var reported: TrailsStatus?
    private var isShown = false
    private var failedSinceIdle = false

    init(report: @escaping (TrailsStatus) -> Void) {
        self.report = report
    }

    var status: TrailsStatus { reported ?? .shown }

    func layerChanged(isShown: Bool, tilesChanged: Bool) -> TrailsCheck {
        self.isShown = isShown
        guard tilesChanged else { return isShown && status != .failed ? .schedule : .keep }
        failedSinceIdle = false
        publish(.shown)
        return .cancel
    }

    func tileFailed(sourceKey: String?, drawnSourceKey: String?) -> TrailsCheck {
        guard isShown, let sourceKey, sourceKey == drawnSourceKey else { return .keep }
        failedSinceIdle = true
        publish(.failed)
        return .cancel
    }

    func idle() -> TrailsCheck {
        let failed = failedSinceIdle
        failedSinceIdle = false
        return isShown && !failed ? .schedule : .cancel
    }

    func checked(drewAny: Bool) {
        if isShown { publish(drewAny ? .shown : .noneHere) }
    }

    func belowMinZoom() {
        if isShown { publish(.shown) }
    }

    private func publish(_ next: TrailsStatus) {
        guard next != reported else { return }
        reported = next
        report(next)
    }
}
