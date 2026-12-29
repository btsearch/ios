import Foundation

struct ShownCoverage {
    enum Content {
        case loading, failed, empty
        case ready(Ready)
    }

    struct Ready {
        let bands: [CoverageBand]
        let band: CoverageBand
        var cell: CoverageCell?
        var metric = CoverageMetric.level
    }

    enum Note {
        case loading, failed, empty, zoomedOut

        var text: LocalizedStringResource {
            switch self {
            case .loading: "Loading coverage"
            case .failed: "Couldn't load the coverage"
            case .empty: "Nobody has measured this station's cells yet"
            case .zoomedOut: "Zoom in to see the coverage"
            }
        }
    }

    enum Legend: Equatable {
        case directions([CoverageCell])
        case count(Int)
        case scale(CoverageMetric, Rat)
    }

    var station: CoverageStation?
    var tabs: [CoverageStation] = []
    var content = Content.loading
    var isZoomedOut = false

    var ready: Ready? {
        guard case let .ready(ready) = content else { return nil }
        return ready
    }

    var note: Note? {
        switch content {
        case .loading: .loading
        case .failed: .failed
        case .empty: .empty
        case .ready: isZoomedOut ? .zoomedOut : nil
        }
    }
}

extension ShownCoverage.Content {
    init(_ bands: [CoverageBand], choice: CoverageChoice) {
        let chosen = bands.first { $0.id == choice.band } ?? bands.first { band in band.cells.contains { $0.id == choice.cellID } }
        guard let band = chosen ?? bands.max(by: { $0.readings < $1.readings }) else {
            self = .empty
            return
        }
        let cell = band.cells.first { $0.id == choice.cellID }
        let offered = cell.map { CoverageMetric.offered(for: $0.rat) } ?? []
        self = .ready(.init(bands: bands, band: band, cell: cell, metric: offered.contains(choice.metric) ? choice.metric : .level))
    }
}

extension ShownCoverage.Ready {
    private static let maxDirections = 4

    var legend: ShownCoverage.Legend {
        if let cell { return .scale(metric, cell.rat) }
        let directions = band.cells.uniqued(by: \.mapLabel)
        return directions.count > Self.maxDirections ? .count(band.cells.count) : .directions(directions)
    }
}
