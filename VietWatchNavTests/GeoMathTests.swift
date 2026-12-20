import XCTest
@testable import VietWatchNav

final class GeoMathTests: XCTestCase {
    func testDistanceBetweenSamePointIsZero() {
        let p = Coordinate(lat: 10.7725, lon: 106.6980)
        XCTAssertEqual(GeoMath.distanceMeters(from: p, to: p), 0, accuracy: 0.001)
    }

    func testDistanceOneDegreeLatitudeApprox111km() {
        let a = Coordinate(lat: 10.0, lon: 106.0)
        let b = Coordinate(lat: 11.0, lon: 106.0)
        let d = GeoMath.distanceMeters(from: a, to: b)
        XCTAssertEqual(d, 111_195, accuracy: 250)
    }

    func testSnapOntoStraightSegment() {
        let a = Coordinate(lat: 10.7700, lon: 106.7000)
        let b = Coordinate(lat: 10.7800, lon: 106.7000)
        let polyline = [a, b]
        let cum = GeoMath.cumulativeDistances(for: polyline)

        // Point slightly east of midpoint
        let query = Coordinate(lat: 10.7750, lon: 106.7001)
        let snap = GeoMath.snap(query, to: polyline, cumulativeDistances: cum)

        XCTAssertNotNil(snap)
        XCTAssertEqual(snap?.segmentIndex, 0)
        XCTAssertEqual(snap?.fractionOnSegment ?? -1, 0.5, accuracy: 0.02)
        XCTAssertLessThan(snap?.distanceFromRouteMeters ?? 999, 20.0)
    }

    func testStripDiacriticsVietnamese() {
        let stripped = NavFormatters.stripDiacritics("Đường Lê Thánh Tôn, Quận 1")
        XCTAssertEqual(stripped, "Duong Le Thanh Ton, Quan 1")
    }
}
