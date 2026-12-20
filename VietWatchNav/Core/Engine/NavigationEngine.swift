import Foundation

/// Pure navigation state machine (decoupled from UI and network).
/// Mirrors Vietmap's `RouteController` architecture: snap-to-route, step progression, off-route & arrival detection.
final class NavigationEngine {
    struct Configuration {
        let offRouteThresholdMeters: Double
        let offRouteConsecutiveHits: Int
        let arrivalThresholdMeters: Double
        let rerouteCooldownSeconds: TimeInterval

        static let `default` = Configuration(
            offRouteThresholdMeters: 45.0,
            offRouteConsecutiveHits: 3,
            arrivalThresholdMeters: 25.0,
            rerouteCooldownSeconds: 8.0
        )
    }

    private let config: Configuration
    private(set) var route: NavRoute
    private var cumulativeDistances: [Double]
    private var lastSegmentIndex: Int = 0
    private var currentStepIndex: Int = 0
    private var offRouteCounter: Int = 0
    private var lastRerouteRequestDate: Date?
    private var hasArrived: Bool = false

    init(route: NavRoute, configuration: Configuration = .default) {
        self.route = route
        self.config = configuration
        self.cumulativeDistances = GeoMath.cumulativeDistances(for: route.coordinates)
    }

    func updateRoute(_ newRoute: NavRoute) {
        self.route = newRoute
        self.cumulativeDistances = GeoMath.cumulativeDistances(for: newRoute.coordinates)
        self.lastSegmentIndex = 0
        self.currentStepIndex = 0
        self.offRouteCounter = 0
        self.hasArrived = false
    }

    func markRerouteTriggered(at date: Date = Date()) {
        self.lastRerouteRequestDate = date
        self.offRouteCounter = 0
    }

    func processLocation(
        _ coordinate: Coordinate,
        speedMps: Double,
        now: Date = Date()
    ) -> (progress: NavProgress, shouldReroute: Bool) {
        guard !route.steps.isEmpty, route.coordinates.count >= 2 else {
            let fallback = makeFallbackProgress(coordinate: coordinate, now: now)
            return (fallback, false)
        }

        let speedKmh = max(0.0, speedMps * 3.6)
        let totalRouteLength = cumulativeDistances.last ?? route.totalDistanceMeters

        // 1. Snap to route
        guard let snap = GeoMath.snap(
            coordinate,
            to: route.coordinates,
            cumulativeDistances: cumulativeDistances,
            hintIndex: lastSegmentIndex
        ) else {
            return (makeFallbackProgress(coordinate: coordinate, now: now), false)
        }

        // 2. Check arrival
        let directToDestination = GeoMath.distanceMeters(from: coordinate, to: route.destinationCoordinate)
        let remainingAlongRoute = max(0.0, totalRouteLength - snap.distanceAlongRouteMeters)

        if hasArrived || (directToDestination <= config.arrivalThresholdMeters && remainingAlongRoute <= 80.0) {
            hasArrived = true
            let lastIdx = route.steps.count - 1
            let progress = NavProgress(
                status: .arrived,
                currentStepIndex: lastIdx,
                displayStepIndex: lastIdx,
                displayManeuver: .arrive,
                displayTitle: ManeuverType.arrive.shortLabel,
                displayStreet: route.destinationName,
                displayInstruction: "Bạn đã đến \(route.destinationName)",
                verbalInstruction: "Bạn đã đến điểm đích.",
                distanceToNextTurnMeters: 0,
                totalRemainingMeters: 0,
                totalRemainingSeconds: 0,
                eta: now,
                speedKmh: speedKmh,
                snappedCoordinate: route.destinationCoordinate,
                isOffRoute: false
            )
            return (progress, false)
        }

        // 3. Check off-route
        let isCurrentlyOffRoute = snap.distanceFromRouteMeters > config.offRouteThresholdMeters
        var shouldReroute = false
        if isCurrentlyOffRoute {
            offRouteCounter += 1
            let canRerouteByCooldown: Bool
            if let last = lastRerouteRequestDate {
                canRerouteByCooldown = now.timeIntervalSince(last) >= config.rerouteCooldownSeconds
            } else {
                canRerouteByCooldown = true
            }
            if offRouteCounter >= config.offRouteConsecutiveHits && canRerouteByCooldown {
                shouldReroute = true
            }
        } else {
            offRouteCounter = 0
            // Advance segment hint only monotonically when on-route to avoid jitter backwards
            if snap.segmentIndex >= lastSegmentIndex {
                lastSegmentIndex = snap.segmentIndex
            }
        }

        // 4. Advance currentStepIndex based on distance along route
        currentStepIndex = resolveStepIndex(segmentIndex: lastSegmentIndex)

        // 5. Compute upcoming maneuver (the NEXT step is what the driver is about to execute!)
        let displayIdx = min(currentStepIndex + 1, route.steps.count - 1)
        let displayStep = route.steps[displayIdx]
        let currentStep = route.steps[currentStepIndex]

        let clampedTurnShapeIdx = min(max(0, currentStep.endShapeIndex), cumulativeDistances.count - 1)
        let turnDistanceAlong = cumulativeDistances[clampedTurnShapeIdx]
        let distanceToNextTurn = max(0.0, turnDistanceAlong - snap.distanceAlongRouteMeters)

        // 6. Scale remaining duration proportionally
        let remainingRatio = totalRouteLength > 1.0 ? (remainingAlongRoute / totalRouteLength) : 0.0
        let remainingSeconds = max(0.0, route.totalDurationSeconds * remainingRatio)
        let eta = now.addingTimeInterval(remainingSeconds)

        let streetText: String
        if displayStep.maneuver == .arrive {
            streetText = route.destinationName
        } else if !displayStep.streetName.isEmpty {
            streetText = displayStep.streetName
        } else {
            streetText = displayStep.instruction
        }

        let progress = NavProgress(
            status: shouldReroute ? .rerouting : .navigating,
            currentStepIndex: currentStepIndex,
            displayStepIndex: displayIdx,
            displayManeuver: displayStep.maneuver,
            displayTitle: displayStep.maneuver.shortLabel,
            displayStreet: streetText,
            displayInstruction: displayStep.instruction,
            verbalInstruction: displayStep.verbalInstruction,
            distanceToNextTurnMeters: distanceToNextTurn,
            totalRemainingMeters: remainingAlongRoute,
            totalRemainingSeconds: remainingSeconds,
            eta: eta,
            speedKmh: speedKmh,
            snappedCoordinate: snap.snappedCoordinate,
            isOffRoute: isCurrentlyOffRoute
        )

        return (progress, shouldReroute)
    }

    private func resolveStepIndex(segmentIndex: Int) -> Int {
        // Keep searching forward from currentStepIndex (last step is arrival)
        let maxTraverseIndex = max(0, route.steps.count - 2)
        var idx = min(currentStepIndex, maxTraverseIndex)
        while idx < maxTraverseIndex {
            let stepEnd = route.steps[idx].endShapeIndex
            if segmentIndex >= stepEnd {
                idx += 1
            } else {
                break
            }
        }
        return idx
    }

    private func makeFallbackProgress(coordinate: Coordinate, now: Date) -> NavProgress {
        NavProgress(
            status: .navigating,
            currentStepIndex: 0,
            displayStepIndex: 0,
            displayManeuver: .straight,
            displayTitle: "Đi thẳng",
            displayStreet: route.destinationName,
            displayInstruction: "Tiếp tục di chuyển",
            verbalInstruction: nil,
            distanceToNextTurnMeters: route.totalDistanceMeters,
            totalRemainingMeters: route.totalDistanceMeters,
            totalRemainingSeconds: route.totalDurationSeconds,
            eta: now.addingTimeInterval(route.totalDurationSeconds),
            speedKmh: 0,
            snappedCoordinate: coordinate,
            isOffRoute: false
        )
    }
}
