import Foundation

/// Projects a local window of the active route into a heading-up 240x240 vector mini-map
/// optimized for Huawei Watch GT 4's LiteOS `<canvas>` (kept under ~22 points / < 350 bytes JSON).
enum MiniMapProjector {
    static let defaultCanvasSize = 240
    static let defaultUserY = 176 // User sits near bottom-center so more road ahead is visible

    static func buildSnapshot(
        route: NavRoute,
        userCoordinate: Coordinate,
        headingDegrees: Double,
        nextTurnCoordinate: Coordinate?,
        rangeMeters: Double = 320.0,
        canvasSize: Int = defaultCanvasSize,
        maxPoints: Int = 22
    ) -> MiniMapSnapshot {
        let userPt = MiniMapPoint(x: canvasSize / 2, y: (canvasSize * defaultUserY) / defaultCanvasSize)
        guard route.coordinates.count >= 2 else {
            return MiniMapSnapshot(
                size: canvasSize,
                userPoint: userPt,
                points: [],
                nextTurnPoint: nil,
                rangeMeters: Int(rangeMeters)
            )
        }

        let cum = GeoMath.cumulativeDistances(for: route.coordinates)
        let snap = GeoMath.snap(userCoordinate, to: route.coordinates, cumulativeDistances: cum)
        let currentAlong = snap?.distanceAlongRouteMeters ?? 0

        let minAlong = max(0.0, currentAlong - 60.0)
        let maxAlong = currentAlong + rangeMeters * 1.45

        // Collect vertices inside [minAlong, maxAlong]
        var windowCoords: [Coordinate] = []
        if let startSample = GeoMath.coordinate(atDistance: minAlong, along: route.coordinates, cumulativeDistances: cum) {
            windowCoords.append(startSample.coord)
        }
        for i in 0..<route.coordinates.count {
            let d = cum[i]
            if d > minAlong && d < maxAlong {
                windowCoords.append(route.coordinates[i])
            }
        }
        if let endSample = GeoMath.coordinate(atDistance: maxAlong, along: route.coordinates, cumulativeDistances: cum) {
            windowCoords.append(endSample.coord)
        }

        // Convert to local heading-up canvas coordinates
        let projected: [CGPointLike] = windowCoords.map { coord in
            projectPoint(
                coord,
                origin: userCoordinate,
                headingDegrees: headingDegrees,
                rangeMeters: rangeMeters,
                canvasSize: canvasSize,
                userY: userPt.y
            )
        }

        // Simplify with Ramer-Douglas-Peucker so Watch GT 4 canvas stays super light & under 1 KB BLE limit
        var simplified = rdpSimplify(projected, epsilon: 2.5)
        if simplified.count > maxPoints {
            simplified = downsampleEvenly(simplified, limit: maxPoints)
        }

        let intPoints = simplified.map { p in
            MiniMapPoint(
                x: clamp(Int(p.x.rounded()), min: -20, max: canvasSize + 20),
                y: clamp(Int(p.y.rounded()), min: -20, max: canvasSize + 20)
            )
        }

        var turnPoint: MiniMapPoint?
        if let turnCoord = nextTurnCoordinate {
            let tp = projectPoint(
                turnCoord,
                origin: userCoordinate,
                headingDegrees: headingDegrees,
                rangeMeters: rangeMeters,
                canvasSize: canvasSize,
                userY: userPt.y
            )
            if tp.x >= 8 && tp.x <= Double(canvasSize - 8) && tp.y >= 8 && tp.y <= Double(canvasSize - 8) {
                turnPoint = MiniMapPoint(x: Int(tp.x.rounded()), y: Int(tp.y.rounded()))
            }
        }

        return MiniMapSnapshot(
            size: canvasSize,
            userPoint: userPt,
            points: intPoints,
            nextTurnPoint: turnPoint,
            rangeMeters: Int(rangeMeters)
        )
    }

    /// Encodes `MiniMapSnapshot.points` as flat `[x0, y0, x1, y1, ...]` for ultra-compact Watch JSON.
    static func flattenPoints(_ points: [MiniMapPoint]) -> [Int] {
        var flat: [Int] = []
        flat.reserveCapacity(points.count * 2)
        for pt in points {
            flat.append(pt.x)
            flat.append(pt.y)
        }
        return flat
    }

    // MARK: - Math Helpers

    private struct CGPointLike {
        let x: Double
        let y: Double
    }

    private static func projectPoint(
        _ target: Coordinate,
        origin: Coordinate,
        headingDegrees: Double,
        rangeMeters: Double,
        canvasSize: Int,
        userY: Int
    ) -> CGPointLike {
        // Local tangent plane (meters East, meters North)
        let latRad = origin.lat * .pi / 180.0
        let metersPerDegLat = 111_132.92
        let metersPerDegLon = 111_319.49 * cos(latRad)

        let east = (target.lon - origin.lon) * metersPerDegLon
        let north = (target.lat - origin.lat) * metersPerDegLat

        // Rotate clockwise by heading so vehicle heading points straight UP (+forward)
        let hRad = headingDegrees * .pi / 180.0
        let cosH = cos(hRad)
        let sinH = sin(hRad)

        let right = east * cosH - north * sinH
        let forward = east * sinH + north * cosH

        let pixelsPerMeter = Double(userY - 24) / max(50.0, rangeMeters)
        let cx = Double(canvasSize) * 0.5 + right * pixelsPerMeter
        let cy = Double(userY) - forward * pixelsPerMeter
        return CGPointLike(x: cx, y: cy)
    }

    private static func rdpSimplify(_ points: [CGPointLike], epsilon: Double) -> [CGPointLike] {
        guard points.count > 2 else { return points }
        let first = points[0]
        let last = points[points.count - 1]

        var maxDist = 0.0
        var maxIdx = 0
        for i in 1..<(points.count - 1) {
            let d = perpendicularDistance(points[i], lineStart: first, lineEnd: last)
            if d > maxDist {
                maxDist = d
                maxIdx = i
            }
        }

        if maxDist > epsilon {
            let left = rdpSimplify(Array(points[0...maxIdx]), epsilon: epsilon)
            let right = rdpSimplify(Array(points[maxIdx..<points.count]), epsilon: epsilon)
            return Array(left.dropLast()) + right
        } else {
            return [first, last]
        }
    }

    private static func perpendicularDistance(_ p: CGPointLike, lineStart a: CGPointLike, lineEnd b: CGPointLike) -> Double {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let len = hypot(dx, dy)
        if len < 1e-6 { return hypot(p.x - a.x, p.y - a.y) }
        return abs(dy * p.x - dx * p.y + b.x * a.y - b.y * a.x) / len
    }

    private static func downsampleEvenly(_ points: [CGPointLike], limit: Int) -> [CGPointLike] {
        guard points.count > limit, limit >= 2 else { return points }
        var out: [CGPointLike] = []
        out.reserveCapacity(limit)
        let step = Double(points.count - 1) / Double(limit - 1)
        for i in 0..<limit {
            let idx = min(points.count - 1, Int((Double(i) * step).rounded()))
            out.append(points[idx])
        }
        return out
    }

    private static func clamp(_ v: Int, min lo: Int, max hi: Int) -> Int {
        Swift.max(lo, Swift.min(hi, v))
    }
}
