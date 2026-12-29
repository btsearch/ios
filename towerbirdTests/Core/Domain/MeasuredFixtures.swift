import Foundation
@testable import towerbird

enum MeasuredFixtures {
    static func cell(_ id: Int, rat: String = "lte", band: Int = 1, stationID: Int = 7, cellID: Int? = nil, samples: Int = 1, geometry: String = "null", footprint: String? = nil, fields: String = #""clid":1"#) -> String {
        """
        {"id":\(id),"rat":"\(rat)","operatorId":6,"bandId":\(band),"bandwidthKhz":null,"supportsEndc":null,"hasUnconfirmedValues":false,
         "sampleCount":\(samples),"personCount":1,"squareCount":1,"firstSeenOn":"2026-03-03","lastSeenOn":"2026-12-14",
         "matchedCellId":\(cellID.map(String.init) ?? "null"),"matchedStationId":\(stationID),"geometry":\(geometry),\(footprint.map { "\"footprint\":\($0)," } ?? "")\(fields)}
        """
    }

    static func geometry(bearing: Double, spread: Double = 60, origin: String = "null") -> String {
        """
        {"origin":\(origin),"bearingDegrees":\(bearing),"spreadDegrees":\(spread),"reachMeters":900,"reachByTimingAdvanceMeters":null,
         "meanRsrqDb":null,"meanSinrDb":null,"levelByDistance":[]}
        """
    }

    static func square(side: Double, latitude: Double = 50.24, longitude: Double = 19.02) -> String {
        let corners = [(0, 0), (side, 0), (side, side), (0, side), (0, 0)].map { "[\(longitude + $0.0),\(latitude + $0.1)]" }
        return #"{"type":"Polygon","coordinates":[[\#(corners.joined(separator: ","))]]}"#
    }

    static func page(_ cells: [String], next: String? = nil) -> String {
        #"{"data":[\#(cells.joined(separator: ","))],"paging":{"limit":200,"nextCursor":\#(next.map { "\"\($0)\"" } ?? "null")}}"#
    }
}
