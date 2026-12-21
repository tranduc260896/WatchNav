import Foundation

/// Evaluates and ranks alternative routes to automatically pick the fastest & least congested path.
enum SmartRouteSelector {
    struct FasterRouteSuggestion: Equatable, Sendable {
        let route: NavRoute
        let savedSeconds: Double
    }

    /// Computes a congestion-aware score (lower is better).
    static func score(_ route: NavRoute, hasAnyLiveTrafficRoute: Bool) -> Double {
        var score = route.totalDurationSeconds

        if let delay = route.trafficDelaySeconds {
            // Penalize stop-and-go congestion so a smoother route wins on ties
            score += delay * 0.35
        } else if route.hasLiveTraffic {
            switch route.trafficLevel {
            case .smooth: break
            case .moderate: score += 30.0
            case .heavy: score += 90.0
            case .unknown: score += 20.0
            }
        } else if hasAnyLiveTrafficRoute {
            // Prefer live-traffic-verified routes unless static shortcut is significantly faster
            score += 60.0
        }

        return score
    }

    /// Deduplicates overlapping routes, ranks by live traffic & speed, and marks the winner `isRecommended = true`.
    static func rank(_ candidates: [NavRoute], maxResults: Int = 3) -> [NavRoute] {
        guard !candidates.isEmpty else { return [] }
        let hasLive = candidates.contains(where: \.hasLiveTraffic)

        let sorted = candidates.sorted { a, b in
            let sa = score(a, hasAnyLiveTrafficRoute: hasLive)
            let sb = score(b, hasAnyLiveTrafficRoute: hasLive)
            if abs(sa - sb) > 1.0 { return sa < sb }
            return a.totalDistanceMeters < b.totalDistanceMeters
        }

        var unique: [NavRoute] = []
        for route in sorted {
            if !unique.contains(where: { areNearlyIdentical($0, route) }) {
                unique.append(route)
            }
            if unique.count >= maxResults { break }
        }

        return unique.enumerated().map { idx, route in
            route.withRecommendation(idx == 0)
        }
    }

    /// Checks whether a newly fetched live-traffic route saves enough time to suggest switching mid-trip.
    static func findBetterAlternative(
        currentRemainingSeconds: Double,
        candidates: [NavRoute],
        minimumSavingsSeconds: Double = 180.0
    ) -> FasterRouteSuggestion? {
        let ranked = rank(candidates, maxResults: 3)
        guard let best = ranked.first else { return nil }
        let saved = currentRemainingSeconds - best.totalDurationSeconds
        guard saved >= minimumSavingsSeconds else { return nil }
        return FasterRouteSuggestion(route: best, savedSeconds: saved)
    }

    private static func areNearlyIdentical(_ a: NavRoute, _ b: NavRoute) -> Bool {
        let maxDist = max(a.totalDistanceMeters, b.totalDistanceMeters, 1.0)
        let distDiffRatio = abs(a.totalDistanceMeters - b.totalDistanceMeters) / maxDist
        guard distDiffRatio < 0.06 else { return false }

        guard let midA = midpoint(of: a.coordinates), let midB = midpoint(of: b.coordinates) else {
            return false
        }
        return GeoMath.distanceMeters(from: midA, to: midB) < 120.0
    }

    private static func midpoint(of coords: [Coordinate]) -> Coordinate? {
        guard !coords.isEmpty else { return nil }
        return coords[coords.count / 2]
    }
}
