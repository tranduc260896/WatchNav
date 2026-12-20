import XCTest
@testable import VietWatchNav

final class NavigationEngineTests: XCTestCase {
    private func makeSampleRoute() -> NavRoute {
        // Simple L-shaped route: North ~111m, then East ~111m
        let p0 = Coordinate(lat: 10.7700, lon: 106.7000)
        let p1 = Coordinate(lat: 10.7710, lon: 106.7000)
        let p2 = Coordinate(lat: 10.7710, lon: 106.7010)

        let steps = [
            RouteStep(
                id: 0,
                maneuver: .depart,
                instruction: "Xuất phát",
                verbalInstruction: nil,
                streetName: "Đường A",
                distanceMeters: 111,
                durationSeconds: 20,
                startShapeIndex: 0,
                endShapeIndex: 1,
                maneuverCoordinate: p0
            ),
            RouteStep(
                id: 1,
                maneuver: .right,
                instruction: "Rẽ phải vào Đường B",
                verbalInstruction: "Rẽ phải vào Đường B",
                streetName: "Đường B",
                distanceMeters: 110,
                durationSeconds: 20,
                startShapeIndex: 1,
                endShapeIndex: 2,
                maneuverCoordinate: p1
            ),
            RouteStep(
                id: 2,
                maneuver: .arrive,
                instruction: "Đến nơi",
                verbalInstruction: nil,
                streetName: "Đích",
                distanceMeters: 0,
                durationSeconds: 0,
                startShapeIndex: 2,
                endShapeIndex: 2,
                maneuverCoordinate: p2
            )
        ]

        return NavRoute(
            providerName: "Test",
            vehicle: .motorcycle,
            coordinates: [p0, p1, p2],
            steps: steps,
            totalDistanceMeters: 221,
            totalDurationSeconds: 40,
            destinationName: "Quán Cà Phê",
            destinationCoordinate: p2
        )
    }

    func testShowsUpcomingTurnAndArrives() {
        let engine = NavigationEngine(route: makeSampleRoute())

        // Halfway along segment 0 -> should display upcoming RIGHT turn (~55m)
        let mid0 = Coordinate(lat: 10.7705, lon: 106.7000)
        let r1 = engine.processLocation(mid0, speedMps: 10)
        XCTAssertEqual(r1.progress.displayManeuver, .right)
        XCTAssertEqual(r1.progress.distanceToNextTurnMeters, 55.6, accuracy: 8.0)
        XCTAssertFalse(r1.shouldReroute)

        // At destination -> arrived
        let dest = Coordinate(lat: 10.7710, lon: 106.7010)
        let r2 = engine.processLocation(dest, speedMps: 0)
        XCTAssertEqual(r2.progress.status, .arrived)
    }

    func testTriggersRerouteAfterConsecutiveOffRouteHits() {
        let engine = NavigationEngine(route: makeSampleRoute())
        let farPoint = Coordinate(lat: 10.7705, lon: 106.7050) // ~500m away

        XCTAssertFalse(engine.processLocation(farPoint, speedMps: 8).shouldReroute)
        XCTAssertFalse(engine.processLocation(farPoint, speedMps: 8).shouldReroute)
        XCTAssertTrue(engine.processLocation(farPoint, speedMps: 8).shouldReroute)
    }
}
