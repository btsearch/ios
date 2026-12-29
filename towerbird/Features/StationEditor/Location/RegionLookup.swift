import MapKit
import SwiftUI

extension View {
    @MainActor
    func regionLookup(for draft: StationDraft, service: TowerbirdService) -> some View {
        task(id: RegionLookupKey(point: draft.regionLookupPoint?.exactKey, attempt: draft.regionLookupAttempt)) {
            guard let point = draft.regionLookupPoint, draft.regionAnsweredAt != point.exactKey else { return }
            try? await Task.sleep(for: InputPause.typing)
            guard !Task.isCancelled else { return }
            do {
                if let region = try await service.region(at: point) { draft.applyRegion(region, at: point) }
            } catch is CancellationError {
                return
            } catch {
                draft.regionLookupDidFail(at: point)
            }
        }
    }
}

private struct RegionLookupKey: Hashable {
    let point: String?
    let attempt: Int
}
