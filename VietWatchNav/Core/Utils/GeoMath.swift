import Foundation
import CoreLocation

struct SnapResult: Equatable, Sendable {
    let segmentIndex: Int
    let fractionOnSegment: Double
    let snappedCoordinate: Coordinate
    let distanceFromRouteMeters: Double
    let distanceAlongRouteMeters: Double
}

enum GeoMath {
    private static let earthRadiusMeters = 6_371_000.0

    /// Haversine distance between two coordinates in meters.
    static func distanceMeters(from a: Coordinate, to b: Coordinate) -> Double {
        let lat1 = a.lat * .pi / 180.0
        let lat2 = b.lat * .pi / 180.0
        let dLat = (b.lat - a.lat) * .pi / 180.0
        let dLon = (b.lon - a.lon) * .pi / 180.0

        let sinLat = sin(dLat / 2.0)
        let sinLon = sin(dLon / 2.0)
        let h = sinLat * sinLat + cos(lat1) * cos(lat2) * sinLon * sinLon
        let c = 2.0 * atan2(sqrt(h), sqrt(max(0.0, 1.0 - h)))
        return earthRadiusMeters * c
    }

    /// Initial compass bearing in degrees [0, 360) from a to b.
    static func bearingDegrees(from a: Coordinate, to b: Coordinate) -> Double {
        let lat1 = a.lat * .pi / 180.0
        let lat2 = b.lat * .pi / 180.0
        let dLon = (b.lon - a.lon) * .pi / 180.0

        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let rad = atan2(y, x)
        return (rad * 180.0 / .pi + 360.0).truncatingRemainder(dividingBy: 360.0)
    }

    /// Precomputes cumulative distance in meters at each vertex of a polyline.
    static func cumulativeDistances(for polyline: [Coordinate]) -> [Double] {
        guard !polyline.isEmpty else { return [] }
        var result = Array(repeating: 0.0, count: polyline.count)
        for i in 1..<polyline.count {
            result[i] = result[i - 1] + distanceMeters(from: polyline[i - 1], to: polyline[i])
        }
        return result
    }

    /// Projects a point onto segment [a, b] using local equirectangular approximation (accurate for road segments).
    static func project(_ p: Coordinate, ontoSegment a: Coordinate, _ b: Coordinate) -> (coordinate: Coordinate, fraction: Double, distanceMeters: Double) {
        let refLatRad = ((a.lat + b.lat) * 0.5) * .pi / 180.0
        let cosLat = cos(refLatRad)

        let ax = a.lon * cosLat
        let ay = a.lat
        let bx = b.lon * cosLat
        let by = b.lat
        let px = p.lon * cosLat
        let py = p.lat

        let dx = bx - ax
        let dy = by - ay
        let lenSq = dx * dx + dy * dy

        let t: Double
        if lenSq <= 1e-18 {
            t = 0.0
        } else {
            let raw = ((px - ax) * dx + (py - ay) * dy) / lenSq
            t = min(1.0, max(0.0, raw))
        }

        let projLat = a.lat + (b.lat - a.lat) * t
        let projLon = a.lon + (b.lon - a.lon) * t
        let proj = Coordinate(lat: projLat, lon: projLon)
        return (proj, t, distanceMeters(from: p, to: proj))
    }

    /// Snaps a GPS coordinate onto the closest segment of a polyline, preferring a window around `hintIndex`.
    static func snap(
        _ point: Coordinate,
        to polyline: [Coordinate],
        cumulativeDistances: [Double],
        hintIndex: Int = 0
    ) -> SnapResult? {
        guard polyline.count >= 2, cumulativeDistances.count == polyline.count else {
            return nil
        }

        let lastSegment = polyline.count - 2
        let clampedHint = min(max(0, hintIndex), lastSegment)

        let windowStart = max(0, clampedHint - 5)
        let windowEnd = min(lastSegment, clampedHint + 40)

        var best = findBestSegment(point: point, polyline: polyline, range: windowStart...windowEnd)

        // If far from local window, search the whole route (handles GPS jumps or fast highway speeds).
        if best.distance > 60.0 {
            best = findBestSegment(point: point, polyline: polyline, range: 0...lastSegment)
        }

        let segLen = distanceMeters(from: polyline[best.index], to: polyline[best.index + 1])
        let along = cumulativeDistances[best.index] + segLen * best.fraction

        return SnapResult(
            segmentIndex: best.index,
            fractionOnSegment: best.fraction,
            snappedCoordinate: best.coord,
            distanceFromRouteMeters: best.distance,
            distanceAlongRouteMeters: along
        )
    }

    private static func findBestSegment(
        point: Coordinate,
        polyline: [Coordinate],
        range: ClosedRange<Int>
    ) -> (index: Int, fraction: Double, coord: Coordinate, distance: Double) {
        var bestIndex = range.lowerBound
        var bestFraction = 0.0
        var bestCoord = polyline[range.lowerBound]
        var bestDistance = Double.greatestFiniteMagnitude

        for i in range {
            let proj = project(point, ontoSegment: polyline[i], polyline[i + 1])
            if proj.distanceMeters < bestDistance {
                bestDistance = proj.distanceMeters
                bestIndex = i
                bestFraction = proj.fraction
                bestCoord = proj.coordinate
            }
        }
        return (bestIndex, bestFraction, bestCoord, bestDistance)
    }

    /// Interpolates a coordinate at a specific distance along a polyline.
    static func coordinate(atDistance meters: Double, along polyline: [Coordinate], cumulativeDistances: [Double]) -> (coord: Coordinate, bearing: Double)? {
        guard polyline.count >= 2, cumulativeDistances.count == polyline.count else { return nil }
        guard let total = cumulativeDistances.last else { return nil }

        let target = min(max(0.0, meters), total)
        for i in 0..<(polyline.count - 1) {
            let d0 = cumulativeDistances[i]
            let d1 = cumulativeDistances[i + 1]
            if target <= d1 || i == polyline.count - 2 {
                let segLen = max(0.0001, d1 - d0)
                let t = min(1.0, max(0.0, (target - d0) / segLen))
                let lat = polyline[i].lat + (polyline[i + 1].lat - polyline[i].lat) * t
                let lon = polyline[i].lon + (polyline[i + 1].lon - polyline[i].lon) * t
                let bearing = bearingDegrees(from: polyline[i], to: polyline[i + 1])
                return (Coordinate(lat: lat, lon: lon), bearing)
            }
        }
        return nil
    }
}
