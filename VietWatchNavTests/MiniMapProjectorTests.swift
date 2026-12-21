import XCTest
@testable import VietWatchNav

final class MiniMapProjectorTests: XCTestCase {
    func testHeadingUpProjectsStraightAheadUpwardAndStaysCompact() {
        let p0 = Coordinate(lat: 10.7700, lon: 106.7000)
        let p1 = Coordinate(lat: 10.7715, lon: 106.7000) // ~166m due North
        let p2 = Coordinate(lat: 10.7715, lon: 106.7015) // ~164m due East (Right turn)

        let route = NavRoute(
            providerName: "Test",
            vehicle: .motorcycle,
            coordinates: [p0, p1, p2],
            steps: [],
            totalDistanceMeters: 330,
            totalDurationSeconds: 60,
            destinationName: "Đích",
            destinationCoordinate: p2
        )

        // Heading 0 (North): p1 should be straight UP (same x ~120, smaller y < 176), p2 should be to the RIGHT (x > 120)
        let snap = MiniMapProjector.buildSnapshot(
            route: route,
            userCoordinate: p0,
            headingDegrees: 0,
            nextTurnCoordinate: p1
        )

        XCTAssertEqual(snap.size, 240)
        XCTAssertGreaterThanOrEqual(snap.points.count, 2)
        XCTAssertLessThanOrEqual(snap.points.count, 22)

        guard let turn = snap.nextTurnPoint else {
            return XCTFail("Expected nextTurnPoint inside range")
        }
        XCTAssertEqual(turn.x, snap.userPoint.x, accuracy: 4)
        XCTAssertLessThan(turn.y, snap.userPoint.y)

        // Verify compact JSON payload fits well under Huawei LiteOS 1 KB BLE limit
        let packet = NavPacket(
            t: "nav",
            st: 1,
            ic: 5,
            d: 166,
            rd: "Le Thanh Ton",
            td: 330,
            eta: "18:25",
            spd: 35,
            vib: 1,
            pts: MiniMapProjector.flattenPoints(snap.points),
            tn: [turn.x, turn.y]
        )
        let data = try? JSONEncoder().encode(packet)
        XCTAssertNotNil(data)
        XCTAssertLessThan(data?.count ?? 9999, 500)
    }
}
