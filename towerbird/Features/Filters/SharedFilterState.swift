import Observation

@MainActor
@Observable
final class SharedFilterState {
    var main = MapFilters() {
        didSet {
            guard main != oldValue else { return }
            for observer in mainObservers { observer(oldValue) }
        }
    }

    var countriesOnMap: [String] = []

    @ObservationIgnored private var mainObservers: [@MainActor (_ old: MapFilters) -> Void] = []

    func observeMain(_ observer: @escaping @MainActor (_ old: MapFilters) -> Void) {
        mainObservers.append(observer)
    }
}
