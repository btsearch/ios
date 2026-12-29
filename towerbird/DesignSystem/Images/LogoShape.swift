import SwiftDraw
import UIKit

struct LogoShape: Equatable, Sendable {
    let fillsSquare: Bool
    let topInsetFraction: CGFloat
}

extension LogoShape {
    private static let cornerSide = 12
    private static let insetHeight = 60

    init(_ svg: SVG) {
        fillsSquare = Self.fillsSquare(svg)
        topInsetFraction = Self.topInsetFraction(of: svg)
    }

    private static func fillsSquare(_ svg: SVG) -> Bool {
        guard svg.size.width > 0, svg.size.height > 0 else { return false }
        let ratio = svg.size.width / svg.size.height
        guard ratio > 0.9, ratio < 1.1, let opacity = opacityRows(of: svg, width: cornerSide, height: cornerSide) else { return false }
        let last = cornerSide - 1
        return [(0, 0), (last, 0), (0, last), (last, last)].allSatisfy { x, y in opacity[y][x] > 200 }
    }

    private static func topInsetFraction(of svg: SVG) -> CGFloat {
        guard svg.size.width > 0, svg.size.height > 0 else { return 0 }
        let width = max(Int(CGFloat(insetHeight) * svg.size.width / svg.size.height), 1)
        let firstDrawn = opacityRows(of: svg, width: width, height: insetHeight)?.firstIndex { row in row.contains { $0 > 100 } }
        return CGFloat(firstDrawn ?? 0) / CGFloat(insetHeight)
    }

    private static func opacityRows(of svg: SVG, width: Int, height: Int) -> [[UInt8]]? {
        guard let image = svg.scaled(CGFloat(width) / svg.size.width).rasterize(scale: 1).cgImage else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard isDrawn else { return nil }
        return (0..<height).map { y in (0..<width).map { x in pixels[(y * width + x) * 4 + 3] } }
    }
}
