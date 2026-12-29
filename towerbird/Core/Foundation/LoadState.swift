import Foundation

enum LoadState<Value> {
    case loading
    case failed(String)
    case loaded(Value)

    var value: Value? {
        if case let .loaded(value) = self { return value }
        return nil
    }

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    var failureMessage: String? {
        if case let .failed(message) = self { return message }
        return nil
    }
}

extension LoadState: Equatable where Value: Equatable {}

extension LoadState: Sendable where Value: Sendable {}

extension LoadState {
    var retrying: LoadState {
        if case .failed = self { return .loading }
        return self
    }

    func showingCached(_ cached: Value?) -> LoadState {
        guard value == nil, let cached else { return self }
        return .loaded(cached)
    }

    func settled(by result: Result<Value, Error>) -> LoadState {
        switch result {
        case let .success(loaded): .loaded(loaded)
        case let .failure(error): value == nil ? .failed(error.localizedDescription) : self
        }
    }

    @MainActor
    static func result(of fetch: () async throws -> Value) async -> Result<Value, Error>? {
        do {
            return .success(try await fetch())
        } catch is CancellationError {
            return nil
        } catch {
            return .failure(error)
        }
    }
}
