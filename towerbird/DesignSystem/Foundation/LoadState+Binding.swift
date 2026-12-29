import SwiftUI

extension Binding {
    @MainActor
    func load<Record: Identifiable>(
        _ id: Record.ID,
        cached: Record?,
        fetch: () async throws -> Record
    ) async where Value == LoadState<Record> {
        if let cached {
            wrappedValue = .loaded(cached)
            return
        }
        if wrappedValue.value?.id != id { wrappedValue = .loading }
        guard let result = await LoadState<Record>.result(of: fetch) else { return }
        switch result {
        case .success: withAnimation(.snappy) { wrappedValue = wrappedValue.settled(by: result) }
        case .failure: wrappedValue = wrappedValue.settled(by: result)
        }
    }
}
