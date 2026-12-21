import Foundation
import MapKit

/// 100% free built-in router using Apple's MKDirections WITH live Vietnam traffic & alternate routes.
final class AppleDirectionsProvider: RoutingProvider {
    let name = "Apple Traffic"
    let supportsLiveTraffic = true

    func calculateRoutes(
        from origin: Coordinate,
        to destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) async throws -> [NavRoute] {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.clCoordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination.clCoordinate))
        request.transportType = vehicle == .walk ? .walking : .automobile
        request.requestsAlternateRoutes = true
        request.departureDate = Date()

        let response = try await MKDirections(request: request).calculate()
        guard !response.routes.isEmpty else {
            throw RoutingError.noRouteFound
        }

        return response.routes.prefix(3).enumerated().compactMap { routeIdx, mkRoute in
            convertRoute(
                mkRoute,
                index: routeIdx,
                destination: destination,
                destinationName: destinationName,
                vehicle: vehicle
            )
        }
    }

    private func convertRoute(
        _ mkRoute: MKRoute,
        index: Int,
        destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) -> NavRoute? {
        let allCoords = extractCoordinates(from: mkRoute.polyline)
        guard allCoords.count >= 2 else { return nil }

        var steps: [RouteStep] = []
        var cursor = 0

        for (idx, step) in mkRoute.steps.enumerated() {
            let stepCoords = extractCoordinates(from: step.polyline)
            let startIdx: Int
            let endIdx: Int

            if let first = stepCoords.first, let last = stepCoords.last {
                startIdx = closestIndex(to: first, in: allCoords, startingAt: cursor)
                endIdx = closestIndex(to: last, in: allCoords, startingAt: startIdx)
                cursor = endIdx
            } else {
                startIdx = cursor
                endIdx = cursor
            }

            let instruction = step.instructions.isEmpty
                ? (idx == 0 ? "Xuất phát" : "Đi thẳng")
                : step.instructions
            let maneuver = inferManeuver(from: instruction, isFirst: idx == 0, isLast: idx == mkRoute.steps.count - 1)

            steps.append(
                RouteStep(
                    id: idx,
                    maneuver: maneuver,
                    instruction: instruction,
                    verbalInstruction: instruction,
                    streetName: extractStreetName(from: instruction),
                    distanceMeters: step.distance,
                    durationSeconds: mkRoute.distance > 0 ? mkRoute.expectedTravelTime * (step.distance / mkRoute.distance) : 0,
                    startShapeIndex: startIdx,
                    endShapeIndex: endIdx,
                    maneuverCoordinate: allCoords[startIdx]
                )
            )
        }

        if let last = steps.last, last.maneuver != .arrive {
            steps.append(
                RouteStep(
                    id: steps.count,
                    maneuver: .arrive,
                    instruction: "Đến \(destinationName)",
                    verbalInstruction: "Bạn đã đến điểm đích.",
                    streetName: destinationName,
                    distanceMeters: 0,
                    durationSeconds: 0,
                    startShapeIndex: allCoords.count - 1,
                    endShapeIndex: allCoords.count - 1,
                    maneuverCoordinate: destination
                )
            )
        }

        let avgKmh = mkRoute.expectedTravelTime > 1 ? (mkRoute.distance / mkRoute.expectedTravelTime) * 3.6 : 0
        let level = Self.estimateTrafficLevel(averageSpeedKmh: avgKmh, vehicle: vehicle)
        let label = mkRoute.name.isEmpty ? "Tuyến \(index + 1)" : "Qua \(mkRoute.name)"

        return NavRoute(
            id: "apple_\(index)_\(Int(mkRoute.distance))_\(Int(mkRoute.expectedTravelTime))",
            providerName: name,
            routeLabel: label,
            vehicle: vehicle,
            coordinates: allCoords,
            steps: steps,
            totalDistanceMeters: mkRoute.distance,
            totalDurationSeconds: mkRoute.expectedTravelTime,
            trafficDelaySeconds: nil,
            trafficLevel: level,
            hasLiveTraffic: vehicle != .walk,
            destinationName: destinationName,
            destinationCoordinate: destination
        )
    }

    static func estimateTrafficLevel(averageSpeedKmh: Double, vehicle: VehicleProfile) -> TrafficLevel {
        if vehicle == .walk { return .smooth }
        if averageSpeedKmh >= 26.0 { return .smooth }
        if averageSpeedKmh >= 17.0 { return .moderate }
        return .heavy
    }

    private func extractCoordinates(from polyline: MKPolyline) -> [Coordinate] {
        let count = polyline.pointCount
        guard count > 0 else { return [] }
        var raw = Array(repeating: kCLLocationCoordinate2DInvalid, count: count)
        polyline.getCoordinates(&raw, range: NSRange(location: 0, length: count))
        return raw.map(Coordinate.init)
    }

    private func closestIndex(to target: Coordinate, in coords: [Coordinate], startingAt start: Int) -> Int {
        guard !coords.isEmpty else { return 0 }
        let safeStart = min(max(0, start), coords.count - 1)
        var bestIdx = safeStart
        var bestDist = Double.greatestFiniteMagnitude
        for i in safeStart..<coords.count {
            let d = GeoMath.distanceMeters(from: target, to: coords[i])
            if d < bestDist {
                bestDist = d
                bestIdx = i
                if d < 1.0 { break }
            }
        }
        return bestIdx
    }

    private func inferManeuver(from text: String, isFirst: Bool, isLast: Bool) -> ManeuverType {
        let lower = text.lowercased()
        if isLast && (lower.contains("đích") || lower.contains("đến") || lower.contains("destination") || lower.contains("arrive")) {
            return .arrive
        }
        if lower.contains("quay đầu") || lower.contains("u-turn") { return .uTurn }
        if lower.contains("vòng xuyến") || lower.contains("roundabout") || lower.contains("bùng binh") { return .roundabout }
        if lower.contains("gắt trái") || lower.contains("sharp left") { return .sharpLeft }
        if lower.contains("gắt phải") || lower.contains("sharp right") { return .sharpRight }
        if lower.contains("chếch trái") || lower.contains("slight left") || lower.contains("keep left") { return .slightLeft }
        if lower.contains("chếch phải") || lower.contains("slight right") || lower.contains("keep right") { return .slightRight }
        if lower.contains("trái") || lower.contains("left") { return .left }
        if lower.contains("phải") || lower.contains("right") { return .right }
        if lower.contains("nhập làn") || lower.contains("merge") { return .merge }
        if isFirst { return .depart }
        return .straight
    }

    private func extractStreetName(from instruction: String) -> String {
        for separator in [" vào ", " trên ", " onto ", " on ", " toward "] {
            if let range = instruction.range(of: separator, options: .caseInsensitive) {
                let tail = String(instruction[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !tail.isEmpty { return tail }
            }
        }
        return instruction
    }
}
