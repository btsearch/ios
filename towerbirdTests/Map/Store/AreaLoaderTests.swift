import Foundation
import Testing
@testable import towerbird

@MainActor
struct AreaLoaderTests {
    private struct Refused: Error {}

    private final class Server {
        var asked: [BBox] = []
        var failure: Error?
    }

    private static let view = BBox(west: 19.0, south: 50.0, east: 19.1, north: 50.1)
    private static let street = BBox(west: 19.04, south: 50.04, east: 19.05, north: 50.05)

    private let server = Server()

    private func loader() -> AreaLoader<String, [Int]> {
        let server = server
        return AreaLoader(limit: { _ in 100 }) { box, _ in
            server.asked.append(box)
            if let failure = server.failure { throw failure }
            return .init(answer: [1, 2, 3], rows: 3, total: 3)
        }
    }

    private func settle() async {
        for _ in 0..<50 { await Task.yield() }
    }

    @Test func aViewInsideTheShownAnswerIsNotAskedAgain() async {
        let loader = loader()

        loader.load(Self.view, query: "pins", after: .zero)
        await settle()
        loader.load(Self.street, query: "pins", after: .zero)
        await settle()

        #expect(server.asked.count == 1)
        #expect(loader.shown?.answer == [1, 2, 3])
        #expect(!loader.isLoading)
    }

    @Test func anotherQueryForTheSameViewIsAsked() async {
        let loader = loader()

        loader.load(Self.view, query: "pins", after: .zero)
        await settle()
        loader.load(Self.view, query: "links", after: .zero)
        await settle()

        #expect(server.asked.count == 2)
    }

    @Test func repeatingARequestStillWaitingAsksOnce() async throws {
        let loader = loader()

        loader.load(Self.view, query: "pins", after: .milliseconds(30))
        loader.load(Self.view, query: "pins", after: .milliseconds(30))
        try await Task.sleep(for: .milliseconds(80))
        await settle()

        #expect(server.asked.count == 1)
    }

    @Test func aFailureStaysUntilTheNextAnswer() async {
        let loader = loader()
        server.failure = Refused()

        loader.load(Self.view, query: "pins", after: .zero)
        await settle()
        #expect(loader.error is Refused)
        #expect(!loader.isLoading)

        server.failure = nil
        loader.reload()
        await settle()
        #expect(loader.error == nil)
        #expect(loader.shown?.answer == [1, 2, 3])
    }

    @Test func forgettingTheShownAnswerAsksAgain() async {
        let loader = loader()

        loader.load(Self.view, query: "pins", after: .zero)
        await settle()
        loader.forget { $0 == "pins" }
        loader.load(Self.street, query: "pins", after: .zero)
        await settle()

        #expect(server.asked.count == 2)
    }

    @Test func requestsAskForTheViewWithAMarginOnAGrid() async throws {
        let loader = loader()

        loader.load(Self.street, query: "pins", after: .zero)
        await settle()

        let asked = try #require(server.asked.first)
        #expect(asked.contains(Self.street))
        #expect(asked != Self.street)
    }
}
