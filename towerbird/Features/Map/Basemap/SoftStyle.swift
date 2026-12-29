import Foundation

struct SoftStyle {
    struct Palette {
        let residential, green, wood, sand, institution, water, building, buildingEdge: String
        let road, roadEdge, major, majorEdge, motorway, motorwayEdge, path, rail, runway, border: String
        let place, minorPlace, roadName, roadNumber, waterName, greenName, stationName, halo: String

        static let light = Palette(
            residential: "#F1EDE5", green: "#D3EBC3", wood: "#C6E4B8", sand: "#F3E9CB", institution: "#EDE8F0",
            water: "#A5D8F0", building: "#E9E4DB", buildingEdge: "#DAD4C9",
            road: "#FFFFFF", roadEdge: "#DDD7CB", major: "#FFF6DC", majorEdge: "#E3D3A6", motorway: "#FFD978", motorwayEdge: "#E5B04A",
            path: "#D8D0C1", rail: "#C9C4BB", runway: "#E2DFE8", border: "#B7AFBF",
            place: "#2C2C30", minorPlace: "#6C6A70", roadName: "#6F6B66", roadNumber: "#9A6A12", waterName: "#3F86AD", greenName: "#4C8A4A",
            stationName: "#4A6FA5", halo: "#FFFFFF"
        )

        static let dark = Palette(
            residential: "#26282D", green: "#24382E", wood: "#213529", sand: "#35322A", institution: "#2B2A33",
            water: "#1B3F59", building: "#2E3036", buildingEdge: "#393C43",
            road: "#41454D", roadEdge: "#1C1E21", major: "#525560", majorEdge: "#1C1E21", motorway: "#7D6A3C", motorwayEdge: "#1C1E21",
            path: "#3A3D44", rail: "#3F424A", runway: "#33353D", border: "#5C5866",
            place: "#F1F1F4", minorPlace: "#A6A7AF", roadName: "#A3A5AD", roadNumber: "#E0BE74", waterName: "#6FA9CC", greenName: "#7DB383",
            stationName: "#8FB2E3", halo: "#1B1D20"
        )
    }

    private typealias Layer = [String: Any]
    private typealias Stop = (zoom: Double, value: Double)

    private enum Pass: String {
        case ground, bridge
    }

    private struct Road {
        let id: String
        let classes: [String]
        let minZoom: Double
        let color, edge: String
        let widths: [Stop]
    }

    private static let tiles = "openmaptiles"
    private static let regular = ["Noto Sans Regular"]
    private static let bold = ["Noto Sans Bold"]
    private static let italic = ["Noto Sans Italic"]

    let palette: Palette
    let land: String

    var document: [String: Any] {
        [
            "version": 8,
            "name": "soft",
            "glyphs": "https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf",
            "sources": [Self.tiles: ["type": "vector", "url": "https://tiles.openfreemap.org/planet"]],
            "layers": ground + roads(.ground) + rails + buildings + roads(.bridge) + borders + roadLabels + naturalLabels + placeLabels,
        ]
    }

    private var ground: [Layer] {
        [
            ["id": "background", "type": "background", "paint": ["background-color": land]],
            fill("residential", of: "landuse", classes: ["residential", "suburb", "neighbourhood", "commercial", "industrial", "retail"], palette.residential),
            fill("institution", of: "landuse", classes: ["school", "university", "college", "kindergarten", "hospital"], palette.institution),
            fill("grass", of: "landcover", classes: ["grass", "wetland"], palette.green),
            fill("wood", of: "landcover", classes: ["wood"], palette.wood),
            fill("sand", of: "landcover", classes: ["sand"], palette.sand),
            fill("green", of: "landuse", classes: ["cemetery", "pitch", "track", "stadium", "playground", "zoo"], palette.green),
            line("waterway", of: "waterway", color: palette.water, widths: [(8, 0.5), (14, 2), (20, 14)], filter: Self.notInTunnel),
            layer("water", "fill", of: "water", filter: Self.notInTunnel, paint: ["fill-color": palette.water]),
            layer("aeroway-area", "fill", of: "aeroway", minZoom: 11, filter: ["all", Self.isArea, Self.classes(["runway", "taxiway", "apron", "helipad"])], paint: ["fill-color": palette.runway]),
            line("runway", of: "aeroway", minZoom: 11, color: palette.runway, widths: [(11, 2), (14, 12), (18, 60)], filter: Self.classes(["runway"])),
            line("taxiway", of: "aeroway", minZoom: 12, color: palette.runway, widths: [(12, 1), (14, 3), (18, 18)], filter: Self.classes(["taxiway"])),
        ]
    }

    private var roadClasses: [Road] {
        [
            Road(id: "service", classes: ["service", "track", "busway"], minZoom: 14.5, color: palette.road, edge: palette.roadEdge, widths: [(14.5, 0.8), (16, 3), (20, 16)]),
            Road(id: "minor", classes: ["minor"], minZoom: 12.5, color: palette.road, edge: palette.roadEdge, widths: [(12.5, 0.6), (14, 2.5), (16, 7), (20, 30)]),
            Road(id: "secondary", classes: ["secondary", "tertiary"], minZoom: 9, color: palette.road, edge: palette.roadEdge, widths: [(9, 0.6), (12, 2), (14, 5), (16, 10), (20, 36)]),
            Road(id: "primary", classes: ["primary", "trunk"], minZoom: 6, color: palette.major, edge: palette.majorEdge, widths: [(6, 0.6), (9, 1.4), (12, 3), (14, 6.5), (16, 12), (20, 40)]),
            Road(id: "motorway", classes: ["motorway"], minZoom: 5, color: palette.motorway, edge: palette.motorwayEdge, widths: [(5, 0.8), (9, 2), (12, 4), (14, 7.5), (16, 13), (20, 42)]),
        ]
    }

    private func roads(_ pass: Pass) -> [Layer] {
        let onBridge: [Any] = [pass == .bridge ? "==" : "!=", ["get", "brunnel"], "bridge"]
        let inTunnel: [Any] = ["match", ["get", "brunnel"], "tunnel", 0.45, 1]
        func filter(_ classes: [String]) -> [Any] { ["all", onBridge, Self.isLine, Self.classes(classes)] }

        let path = line("path-\(pass.rawValue)", of: "transportation", minZoom: 15.5, color: palette.path, widths: [(15.5, 0.8), (18, 2.2)], dash: [2, 1.5], filter: filter(["path"]))
        let edges = roadClasses.map { road in
            let widths = road.widths.map { (zoom: $0.zoom, value: $0.value + ($0.zoom < 12 ? 0.8 : 1.6)) }
            return line("\(road.id)-edge-\(pass.rawValue)", of: "transportation", minZoom: road.minZoom + 1, color: road.edge, widths: widths, opacity: inTunnel, filter: filter(road.classes))
        }
        let surfaces = roadClasses.map { road in
            line("\(road.id)-\(pass.rawValue)", of: "transportation", minZoom: road.minZoom, color: road.color, widths: road.widths, opacity: inTunnel, filter: filter(road.classes))
        }
        return [path] + edges + surfaces
    }

    private var rails: [Layer] {
        func visible(_ kind: String) -> [Any] { ["all", Self.notInTunnel, Self.classes([kind])] }
        return [
            line("tram", of: "transportation", minZoom: 14, color: palette.rail, widths: [(14, 0.5), (17, 1), (20, 2)], opacity: 0.7, filter: visible("transit")),
            line("rail", of: "transportation", minZoom: 11, color: palette.rail, widths: [(11, 0.6), (15, 1.4), (20, 4)], filter: visible("rail")),
            line("rail-ties", of: "transportation", minZoom: 15, color: palette.rail, widths: [(15, 3.5), (20, 11)], dash: [0.2, 3], filter: visible("rail")),
        ]
    }

    private var buildings: [Layer] {
        [layer("building", "fill", of: "building", minZoom: 14, paint: [
            "fill-color": palette.building,
            "fill-outline-color": palette.buildingEdge,
            "fill-opacity": ["interpolate", ["linear"], ["zoom"], 14, 0, 15, 1],
        ])]
    }

    private var borders: [Layer] {
        let onLand: [Any] = ["!=", ["get", "maritime"], 1]
        return [
            line("border-region", of: "boundary", minZoom: 5, color: palette.border, widths: [(5, 0.5), (10, 1)], dash: [3, 2], opacity: 0.6, filter: ["all", ["==", ["get", "admin_level"], 4], onLand]),
            line("border-country", of: "boundary", color: palette.border, widths: [(3, 0.8), (6, 1.4), (12, 2.4)], filter: ["all", ["==", ["get", "admin_level"], 2], onLand]),
        ]
    }

    private var roadLabels: [Layer] {
        [
            label("road-name-minor", of: "transportation_name", minZoom: 15, color: palette.roadName, font: Self.regular, sizes: [(15, 11), (18, 13)], alongLine: true, filter: Self.classes(["minor", "service", "track", "path"])),
            label("road-name", of: "transportation_name", minZoom: 13, color: palette.roadName, font: Self.regular, sizes: [(13, 11), (17, 14)], alongLine: true, filter: Self.classes(["primary", "secondary", "tertiary", "trunk"])),
            label("road-number", of: "transportation_name", minZoom: 9, text: ["get", "ref"], color: palette.roadNumber, font: Self.bold, sizes: [(9, 9), (14, 11)], alongLine: true, spacing: 350, isUpright: true, filter: ["all", ["has", "ref"], Self.classes(["motorway", "trunk", "primary"])]),
        ]
    }

    private var naturalLabels: [Layer] {
        [
            label("water-line-name", of: "waterway", minZoom: 12, color: palette.waterName, font: Self.italic, sizes: [(12, 11), (16, 14)], alongLine: true),
            label("water-name", of: "water_name", minZoom: 4, color: palette.waterName, font: Self.italic, sizes: [(4, 11), (12, 14)], filter: Self.isPoint),
            label("lake-name", of: "water_name", minZoom: 4, color: palette.waterName, font: Self.italic, sizes: [(4, 11), (12, 14)], alongLine: true, filter: Self.isLine),
            label("park-name", of: "poi", minZoom: 14, color: palette.greenName, font: Self.regular, sizes: [(14, 11), (18, 13)], filter: ["all", Self.classes(["park", "garden", "zoo"]), ["<=", ["get", "rank"], 25]]),
            label("station-name", of: "poi", minZoom: 13, color: palette.stationName, font: Self.bold, sizes: [(13, 10), (18, 13)], filter: ["all", Self.classes(["railway"]), ["match", ["get", "subclass"], ["station", "halt"], true, false]]),
            label("airport-name", of: "aerodrome_label", minZoom: 9, color: palette.stationName, font: Self.bold, sizes: [(9, 10), (14, 13)], filter: ["has", "iata"]),
        ]
    }

    private var placeLabels: [Layer] {
        [
            label("quarter", of: "place", minZoom: 12, maxZoom: 16, color: palette.minorPlace, font: Self.regular, sizes: [(12, 11), (15, 14)], filter: Self.classes(["suburb", "quarter", "neighbourhood"])),
            label("village", of: "place", minZoom: 10.5, color: palette.minorPlace, font: Self.regular, sizes: [(10, 11), (15, 16)], filter: Self.classes(["village", "hamlet"])),
            label("town", of: "place", minZoom: 7.5, maxZoom: 16, color: palette.place, font: Self.regular, sizes: [(7, 11), (14, 18)], filter: Self.classes(["town"])),
            label("city", of: "place", minZoom: 4, maxZoom: 13.5, color: palette.place, font: Self.bold, sizes: [(4, 11), (8, 15), (13, 24)], filter: Self.classes(["city"])),
            label("country", of: "place", minZoom: 2, maxZoom: 7, color: palette.minorPlace, font: Self.bold, sizes: [(2, 11), (6, 18)], filter: Self.classes(["country"])),
        ]
    }

    private static var isPoint: [Any] { geometry(["Point", "MultiPoint"]) }
    private static var isLine: [Any] { geometry(["LineString", "MultiLineString"]) }
    private static var isArea: [Any] { geometry(["Polygon", "MultiPolygon"]) }

    private static func geometry(_ types: [String]) -> [Any] {
        ["match", ["geometry-type"], types, true, false]
    }

    private static var notInTunnel: [Any] { ["!=", ["get", "brunnel"], "tunnel"] }

    private static func classes(_ names: [String]) -> [Any] {
        ["match", ["get", "class"], names, true, false]
    }

    private static func byZoom(_ stops: [Stop], base: Double = 1) -> [Any] {
        ["interpolate", ["exponential", base], ["zoom"]] + stops.flatMap { [$0.zoom, $0.value] as [Any] }
    }

    private func layer(_ id: String, _ type: String, of source: String, minZoom: Double? = nil, maxZoom: Double? = nil, filter: [Any]? = nil, layout: Layer = [:], paint: Layer) -> Layer {
        var layer: Layer = ["id": id, "type": type, "source": Self.tiles, "source-layer": source, "layout": layout, "paint": paint]
        layer["minzoom"] = minZoom
        layer["maxzoom"] = maxZoom
        layer["filter"] = filter
        return layer
    }

    private func fill(_ id: String, of source: String, classes: [String], _ color: String) -> Layer {
        layer(id, "fill", of: source, filter: Self.classes(classes), paint: ["fill-color": color])
    }

    private func line(
        _ id: String, of source: String, minZoom: Double? = nil, color: String, widths: [Stop],
        dash: [Double]? = nil, opacity: Any = 1, filter: [Any]
    ) -> Layer {
        var paint: Layer = ["line-color": color, "line-width": Self.byZoom(widths, base: 1.4), "line-opacity": opacity]
        paint["line-dasharray"] = dash
        return layer(id, "line", of: source, minZoom: minZoom, filter: filter, layout: ["line-cap": dash == nil ? "round" : "butt", "line-join": "round"], paint: paint)
    }

    private func label(
        _ id: String, of source: String, minZoom: Double, maxZoom: Double? = nil, text: [Any] = ["coalesce", ["get", "name:latin"], ["get", "name"]],
        color: String, font: [String], sizes: [Stop], alongLine: Bool = false, spacing: Double = 300, isUpright: Bool = false, filter: [Any]? = nil
    ) -> Layer {
        var layout: Layer = ["text-field": text, "text-font": font, "text-size": Self.byZoom(sizes), "text-max-width": 8]
        if alongLine {
            layout["symbol-placement"] = "line"
            layout["symbol-spacing"] = spacing
        }
        if isUpright { layout["text-rotation-alignment"] = "viewport" }
        return layer(id, "symbol", of: source, minZoom: minZoom, maxZoom: maxZoom, filter: filter, layout: layout, paint: [
            "text-color": color, "text-halo-color": palette.halo, "text-halo-width": 1.4, "text-halo-blur": 0.4,
        ])
    }
}
