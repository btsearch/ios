import Foundation
import SwiftDraw
import Testing
@testable import towerbird

struct LogoShapeTests {
    private static func shape(_ viewBox: String, _ rect: String) throws -> LogoShape {
        let source = #"<svg xmlns="http://www.w3.org/2000/svg" viewBox="\#(viewBox)"><rect \#(rect) fill="black"/></svg>"#
        return LogoShape(try #require(SVG(data: Data(source.utf8))))
    }

    @Test
    func theEmptyPartAboveALogoIsMeasuredFromTheTop() throws {
        let low = try Self.shape("0 0 100 100", #"x="0" y="60" width="100" height="30""#)
        #expect(abs(low.topInsetFraction - 0.6) < 0.03)
        #expect(!low.fillsSquare)

        #expect(try Self.shape("0 0 160 40", #"width="160" height="40""#) == LogoShape(fillsSquare: false, topInsetFraction: 0))
        #expect(try Self.shape("0 0 100 100", #"width="100" height="100""#) == LogoShape(fillsSquare: true, topInsetFraction: 0))
    }
}
