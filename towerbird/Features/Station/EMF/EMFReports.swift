import Observation

@MainActor
@Observable
final class EMFReports {
    let target: StationTarget
    private(set) var state: LoadState<[EMFReport]>?

    init(target: StationTarget) {
        self.target = target
    }

    func refresh(isShown: Bool, force: Bool, service: TowerbirdService) async {
        guard isShown else {
            state = nil
            return
        }
        if force || state?.value == nil { await load(service: service) }
    }

    func load(service: TowerbirdService) async {
        state = (state ?? .loading).retrying
        let target = target
        guard let result = await LoadState<[EMFReport]>.result(of: { try await service.emfReports(for: target) }) else { return }
        state = (state ?? .loading).settled(by: result)
    }
}
