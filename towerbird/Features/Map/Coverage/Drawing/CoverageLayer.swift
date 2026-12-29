import Foundation

struct CoverageLayer: Equatable {
    static let minZoom = 12.0
    static let widestFitZoom = minZoom + 0.05

    let squares: CoverageSquares?
    let shapes: CoverageShapes
    let pickedCellID: Int?
}

struct CoverageSquares: VectorTileLayer {
    struct Picked: Equatable {
        let rat: Rat
        let metric: CoverageMetric
    }

    let tileJSON: URL
    let attempt: Int
    let colorIndexes: [Int: Int?]
    let picked: Picked?
}

extension CoverageLayer {
    init(_ ready: ShownCoverage.Ready, station: CoverageStation, tileJSON: URL?, attempt: Int, wedgeMeters: Double) {
        let cells = ready.band.cells
        squares = tileJSON.map { tileJSON in
            CoverageSquares(
                tileJSON: tileJSON,
                attempt: attempt,
                colorIndexes: Dictionary(cells.map { ($0.id, $0.colorIndex) }, uniquingKeysWith: { first, _ in first }),
                picked: ready.cell.map { .init(rat: $0.rat, metric: ready.metric) }
            )
        }
        shapes = CoverageShapes(cells: cells, latitude: station.latitude, longitude: station.longitude, operatorColor: station.brand.hex, wedgeMeters: wedgeMeters)
        pickedCellID = ready.cell?.id
    }
}
