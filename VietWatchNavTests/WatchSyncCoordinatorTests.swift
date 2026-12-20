import XCTest
@testable import VietWatchNav

private final class MockWatchTransport: WatchTransport {
    let displayName = "Mock"
    var sentMessages: [WatchAlertMessage] = []
    var stopCount = 0

    func requestAuthorization() async -> Bool { true }
    func send(_ message: WatchAlertMessage) { sentMessages.append(message) }
    func sendStop() { stopCount += 1 }
}

final class WatchSyncCoordinatorTests: XCTestCase {
    private func makeProgress(
        status: NavStatus = .navigating,
        displayStepIndex: Int = 1,
        maneuver: ManeuverType = .right,
        distance: Double,
        street: String = "Lê Thánh Tôn"
    ) -> NavProgress {
        NavProgress(
            status: status,
            currentStepIndex: max(0, displayStepIndex - 1),
            displayStepIndex: displayStepIndex,
            displayManeuver: maneuver,
            displayTitle: maneuver.shortLabel,
            displayStreet: street,
            displayInstruction: "Rẽ phải vào \(street)",
            verbalInstruction: nil,
            distanceToNextTurnMeters: distance,
            totalRemainingMeters: distance + 500,
            totalRemainingSeconds: 180,
            eta: Date(timeIntervalSince1970: 1_700_000_000),
            speedKmh: 36,
            snappedCoordinate: Coordinate(lat: 10.77, lon: 106.70),
            isOffRoute: false
        )
    }

    func testSendsOnNewStepAndMilestonesWithoutSpam() {
        let mock = MockWatchTransport()
        let coordinator = WatchSyncCoordinator(transport: mock)
        let t0 = Date(timeIntervalSince1970: 1000)

        // Initial step at 650m -> should send immediately
        coordinator.evaluate(makeProgress(distance: 650), now: t0)
        XCTAssertEqual(mock.sentMessages.count, 1)

        // 600m (no milestone crossed) -> should NOT send
        coordinator.evaluate(makeProgress(distance: 600), now: t0.addingTimeInterval(5))
        XCTAssertEqual(mock.sentMessages.count, 1)

        // Cross 500m milestone -> should send
        coordinator.evaluate(makeProgress(distance: 480), now: t0.addingTimeInterval(10))
        XCTAssertEqual(mock.sentMessages.count, 2)

        // 460m (already passed 500m) -> should NOT send
        coordinator.evaluate(makeProgress(distance: 460), now: t0.addingTimeInterval(15))
        XCTAssertEqual(mock.sentMessages.count, 2)

        // Cross 250m and 120m together -> should send once
        coordinator.evaluate(makeProgress(distance: 110), now: t0.addingTimeInterval(20))
        XCTAssertEqual(mock.sentMessages.count, 3)

        // New step -> should send immediately even inside cooldown
        coordinator.evaluate(makeProgress(displayStepIndex: 2, maneuver: .left, distance: 300), now: t0.addingTimeInterval(21))
        XCTAssertEqual(mock.sentMessages.count, 4)
        XCTAssertTrue(mock.sentMessages.last?.title.contains("←") ?? false)
    }

    func testArrivalSentOnlyOnce() {
        let mock = MockWatchTransport()
        let coordinator = WatchSyncCoordinator(transport: mock)
        let t0 = Date(timeIntervalSince1970: 1000)

        coordinator.evaluate(makeProgress(status: .arrived, maneuver: .arrive, distance: 0), now: t0)
        coordinator.evaluate(makeProgress(status: .arrived, maneuver: .arrive, distance: 0), now: t0.addingTimeInterval(5))
        XCTAssertEqual(mock.sentMessages.count, 1)
    }
}
