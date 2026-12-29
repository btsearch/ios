import CoreLocation
import Observation

@MainActor
@Observable
final class MeasureSession {
    private(set) var reference: CLLocationCoordinate2D? {
        didSet { if (reference == nil) != (oldValue == nil) { onActiveChange?() } }
    }
    @ObservationIgnored var onActiveChange: (() -> Void)?
    var target: CLLocationCoordinate2D?
    var showsCircle = MapDefaults.showsMeasureCircle {
        didSet { MapDefaults.showsMeasureCircle = showsCircle }
    }
    private(set) var saved: [SavedMeasurement] = []

    var isActive: Bool { reference != nil }

    var currentReading: MeasureReading? {
        if let reference {
            return target.map { MeasureReading(reference: reference, target: $0) }
        }
        return saved.last?.reading
    }

    func start(at coordinate: CLLocationCoordinate2D) {
        target = nil
        reference = coordinate
    }

    func save() {
        guard let reference, let target else { return }
        saved.append(SavedMeasurement(reading: MeasureReading(reference: reference, target: target)))
        clear()
    }

    func clear() {
        reference = nil
        target = nil
    }

    func clearSaved() {
        saved = []
    }
}
