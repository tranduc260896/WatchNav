import XCTest
@testable import VietWatchNav

final class PolylineDecoderTests: XCTestCase {
    func testDecodePrecision5GoogleExample() {
        let encoded = "_p~iF~ps|U_ulLnnqC_mqNvxq`@"
        let coords = PolylineDecoder.decode(encoded, precision: 5)

        XCTAssertEqual(coords.count, 3)
        XCTAssertEqual(coords[0].lat, 38.5, accuracy: 0.00001)
        XCTAssertEqual(coords[0].lon, -120.2, accuracy: 0.00001)
        XCTAssertEqual(coords[1].lat, 40.7, accuracy: 0.00001)
        XCTAssertEqual(coords[1].lon, -120.95, accuracy: 0.00001)
        XCTAssertEqual(coords[2].lat, 43.252, accuracy: 0.00001)
        XCTAssertEqual(coords[2].lon, -126.453, accuracy: 0.00001)
    }

    func testDecodeEmptyString() {
        XCTAssertTrue(PolylineDecoder.decode("", precision: 6).isEmpty)
    }
}
