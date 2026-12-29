import Foundation

enum Directions {
    static func groups(of degrees: [Double], spread: Double) -> [[Double]] {
        let sorted = Set(degrees.map(withinCircle)).sorted()
        guard let first = sorted.first, let last = sorted.last else { return [] }
        let gaps = [first + 360 - last] + zip(sorted.dropFirst(), sorted).map { $0 - $1 }
        let start = indexOfWidest(gaps)
        return split(Array(sorted[start...] + sorted[..<start]), spread: spread)
            .sorted { ($0.min() ?? 0) < ($1.min() ?? 0) }
    }

    static func withinCircle(_ degrees: Double) -> Double {
        (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
    }

    static func mean(of degrees: [Double]) -> Double {
        let radians = degrees.map { $0 * .pi / 180 }
        let east = radians.reduce(0) { $0 + sin($1) }
        let north = radians.reduce(0) { $0 + cos($1) }
        return withinCircle(atan2(east, north) * 180 / .pi)
    }

    static func wholeDegrees(_ degrees: Double) -> Int {
        Int(withinCircle(degrees).rounded()) % 360
    }

    private static func split(_ run: [Double], spread: Double) -> [[Double]] {
        guard let first = run.first, let last = run.last, withinCircle(last - first) > spread else { return [run] }
        let cut = indexOfWidest(zip(run.dropFirst(), run).map { withinCircle($0 - $1) }) + 1
        return split(Array(run[..<cut]), spread: spread) + split(Array(run[cut...]), spread: spread)
    }

    private static func indexOfWidest(_ gaps: [Double]) -> Int {
        gaps.indices.reduce(0) { gaps[$1] > gaps[$0] ? $1 : $0 }
    }
}
