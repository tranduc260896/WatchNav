import XCTest
@testable import VietWatchNav

final class SmartRouteSelectorTests: XCTestCase {
    private func makeRoute(
        id: String,
        midLat: Double,
        midLon: Double,
        distance: Double,
        duration: Double,
        delay: Double? = nil,
        level: TrafficLevel,
        hasLive: Bool = true
    ) -> NavRoute {
        let coords = [
            Coordinate(lat: 10.7700, lon: 106.7000),
            Coordinate(lat: midLat, lon: midLon),
            Coordinate(lat: 10.7900, lon: 106.7200)
        ]
        return NavRoute(
            id: id,
            providerName: hasLive ? "Apple Traffic" : "Valhalla OSM",
            routeLabel: "Route \(id)",
            vehicle: .motorcycle,
            coordinates: coords,
            steps: [],
            totalDistanceMeters: distance,
            totalDurationSeconds: duration,
            trafficDelaySeconds: delay,
            trafficLevel: level,
            hasLiveTraffic: hasLive,
            destinationName: "Đích",
            destinationCoordinate: coords[2]
        )
    }

    func testPrefersSmoothFasterRouteOverCongestedShorterRoute() {
        let jammedShort = makeRoute(
            id: "jammed",
            midLat: 10.7800,
            midLon: 106.7050,
            distance: 3200,
            duration: 960, // 16 min (heavy jam)
            delay: 420,
            level: .heavy
        )
        let smoothLonger = makeRoute(
            id: "smooth",
            midLat: 10.7860,
            midLon: 106.7150,
            distance: 4100,
            duration: 600, // 10 min (clear)
            delay: 0,
            level: .smooth
        )

        let ranked = SmartRouteSelector.rank([jammedShort, smoothLonger])
        XCTAssertEqual(ranked.count, 2)
        XCTAssertEqual(ranked[0].id, "smooth")
        XCTAssertTrue(ranked[0].isRecommended)
        XCTAssertFalse(ranked[1].isRecommended)
    }

    func testDeduplicatesNearlyIdenticalRoutesKeepingLiveTraffic() {
        let live = makeRoute(
            id: "live",
            midLat: 10.7800,
            midLon: 106.7100,
            distance: 3500,
            duration: 620,
            level: .smooth,
            hasLive: true
        )
        let staticCopy = makeRoute(
            id: "static",
            midLat: 10.7801,
            midLon: 106.7101,
            distance: 3520,
            duration: 615,
            level: .unknown,
            hasLive: false
        )

        let ranked = SmartRouteSelector.rank([staticCopy, live])
        XCTAssertEqual(ranked.count, 1)
        XCTAssertEqual(ranked[0].id, "live")
    }

    func testFindsFasterAlternativeOnlyWhenSavingAtLeastThreeMinutes() {
        let faster = makeRoute(
            id: "fast",
            midLat: 10.7850,
            midLon: 106.7180,
            distance: 4000,
            duration: 480, // 8 min
            level: .smooth
        )

        // Current remaining 12 min (720s) -> saves 4 min (240s >= 180s) -> suggest!
        let suggestion = SmartRouteSelector.findBetterAlternative(
            currentRemainingSeconds: 720,
            candidates: [faster],
            minimumSavingsSeconds: 180
        )
        XCTAssertNotNil(suggestion)
        XCTAssertEqual(suggestion?.savedSeconds ?? 0, 240, accuracy: 0.1)

        // Current remaining 10 min (600s) -> saves only 2 min (120s < 180s) -> ignore
        let smallSaving = SmartRouteSelector.findBetterAlternative(
            currentRemainingSeconds: 600,
            candidates: [faster],
            minimumSavingsSeconds: 180
        )
        XCTAssertNil(smallSaving)
    }
}
