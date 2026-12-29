import Foundation

struct MapCredit: Hashable {
    struct Entry: Hashable {
        let title: String
        let url: URL
    }

    let line: String
    let entries: [Entry]

    func prepending(_ entry: Entry) -> MapCredit {
        MapCredit(line: line, entries: [entry] + entries)
    }
}

enum MapCredits {
    private static let openStreetMapData = entry("© OpenStreetMap contributors", "https://www.openstreetmap.org/copyright")
    private static let cartoStyle = entry("© CARTO", "https://carto.com/attributions")
    static let btsearch = MapCredit.Entry(title: "© BTSearch", url: Server.official.webURL)
    static let measurements = entry("© BTSearch contributors, ODbL", "https://opendatacommons.org/licenses/odbl/")

    static let carto = MapCredit(line: "© CARTO © OpenStreetMap", entries: [cartoStyle, openStreetMapData])

    static let openStreetMap = MapCredit(line: "© OpenStreetMap contributors", entries: [openStreetMapData])

    static let openFreeMap = MapCredit(
        line: "OpenFreeMap © OpenMapTiles © OpenStreetMap",
        entries: [
            entry("OpenFreeMap", "https://openfreemap.org"),
            entry("© OpenMapTiles", "https://www.openmaptiles.org/"),
            openStreetMapData,
        ]
    )

    private static let esriSource = "Tiles © Esri - Source: Esri, Vantor, Earthstar Geographics, and the GIS User Community"

    static let satellite = MapCredit(
        line: "Powered by Esri",
        entries: [
            entry("Powered by Esri", "https://www.esri.com"),
            entry(esriSource, "https://www.arcgis.com/home/item.html?id=10df2279f9684e4a9f6a7f08febac2a9"),
        ]
    )

    static let openTopoMap = MapCredit(
        line: "© OpenTopoMap (CC-BY-SA) © OpenStreetMap",
        entries: [
            openStreetMapData,
            entry("SRTM", "http://viewfinderpanoramas.org"),
            entry("© OpenTopoMap", "https://opentopomap.org"),
            entry("CC-BY-SA", "https://creativecommons.org/licenses/by-sa/3.0/"),
        ]
    )

    private static func entry(_ title: String, _ url: String) -> MapCredit.Entry {
        MapCredit.Entry(title: title, url: URL(string: url) ?? Server.official.webURL)
    }
}
