import Foundation

/// Optional FREE-tier TomTom Routing API v1 (20,000 requests/month free, no credit card).
/// Supports native `motorcycle` + live `traffic=true` + exact `trafficDelayInSeconds` + up to 3 alternates!
final class TomTomRoutingProvider: RoutingProvider {
    let name = "TomTom Traffic"
    let supportsLiveTraffic = true

    private let apiKeyProvider: () -> String
    private let session: URLSession

    init(apiKeyProvider: @escaping () -> String, session: URLSession = .shared) {
        self.apiKeyProvider = apiKeyProvider
        self.session = session
    }

    func calculateRoutes(
        from origin: Coordinate,
        to destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) async throws -> [NavRoute] {
        let key = apiKeyProvider().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            throw RoutingError.missingAPIKey("TomTom")
        }

        let path = String(format: "%.6f,%.6f:%.6f,%.6f", origin.lat, origin.lon, destination.lat, destination.lon)
        var components = URLComponents(string: "https://api.tomtom.com/routing/1/calculateRoute/\(path)/json")!
        components.queryItems = [
            URLQueryItem(name: "key", value: key),
            URLQueryItem(name: "traffic", value: "true"),
            URLQueryItem(name: "travelMode", value: vehicle.tomtomTravelMode),
            URLQueryItem(name: "routeType", value: "fastest"),
            URLQueryItem(name: "maxAlternatives", value: "2"),
            URLQueryItem(name: "instructionsType", value: "text"),
            URLQueryItem(name: "language", value: "vi-VN"),
            URLQueryItem(name: "computeTravelTimeFor", value: "all")
        ]

        guard let url = components.url else {
            throw RoutingError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12.0
        request.setValue("VietWatchNav/1.1", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw RoutingError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw RoutingError.serverError("TomTom HTTP \(http.statusCode)")
        }

        let decoded = try JSONDecoder().decode(TomTomResponse.self, from: data)
        let routes = decoded.routes.enumerated().compactMap { idx, r in
            convertRoute(r, index: idx, destination: destination, destinationName: destinationName, vehicle: vehicle)
        }
        guard !routes.isEmpty else {
            throw RoutingError.noRouteFound
        }
        return routes
    }

    private func convertRoute(
        _ route: TomTomResponse.Route,
        index: Int,
        destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) -> NavRoute? {
        guard let leg = route.legs.first else { return nil }
        let coords = leg.points.map { Coordinate(lat: $0.latitude, lon: $0.longitude) }
        guard coords.count >= 2 else { return nil }

        let rawInstructions = route.guidance?.instructions ?? []
        var steps: [RouteStep] = []
        var cursor = 0

        for (i, inst) in rawInstructions.enumerated() {
            let pt = Coordinate(lat: inst.point.latitude, lon: inst.point.longitude)
            let startIdx = closestIndex(to: pt, in: coords, startingAt: cursor)
            cursor = startIdx
            let nextOffset = (i + 1 < rawInstructions.count)
                ? rawInstructions[i + 1].routeOffsetInMeters
                : route.summary.lengthInMeters
            let segDist = max(0.0, Double(nextOffset - inst.routeOffsetInMeters))
            let nextTime = (i + 1 < rawInstructions.count)
                ? (rawInstructions[i + 1].travelTimeInSeconds ?? route.summary.travelTimeInSeconds)
                : route.summary.travelTimeInSeconds
            let segTime = max(0.0, Double(nextTime - (inst.travelTimeInSeconds ?? 0)))

            let text = inst.message ?? ManeuverType.straight.shortLabel
            let street = inst.street ?? text

            steps.append(
                RouteStep(
                    id: i,
                    maneuver: Self.mapManeuver(inst.maneuver),
                    instruction: text,
                    verbalInstruction: text,
                    streetName: street,
                    distanceMeters: segDist,
                    durationSeconds: segTime,
                    startShapeIndex: startIdx,
                    endShapeIndex: startIdx,
                    maneuverCoordinate: coords[startIdx]
                )
            )
        }

        // Fill endShapeIndex of each step to next step's startShapeIndex
        for i in 0..<steps.count {
            let endIdx = (i + 1 < steps.count) ? steps[i + 1].startShapeIndex : (coords.count - 1)
            let s = steps[i]
            steps[i] = RouteStep(
                id: s.id,
                maneuver: s.maneuver,
                instruction: s.instruction,
                verbalInstruction: s.verbalInstruction,
                streetName: s.streetName,
                distanceMeters: s.distanceMeters,
                durationSeconds: s.durationSeconds,
                startShapeIndex: s.startShapeIndex,
                endShapeIndex: max(s.startShapeIndex, endIdx),
                maneuverCoordinate: s.maneuverCoordinate
            )
        }

        let delay = Double(route.summary.trafficDelayInSeconds ?? 0)
        let totalTime = Double(route.summary.travelTimeInSeconds)
        let delayRatio = totalTime > 1 ? (delay / totalTime) : 0
        let trafficLevel: TrafficLevel
        if delay >= 240 || delayRatio >= 0.25 {
            trafficLevel = .heavy
        } else if delay >= 60 || delayRatio >= 0.10 {
            trafficLevel = .moderate
        } else {
            trafficLevel = .smooth
        }

        let mainRoad = steps
            .filter { !$0.streetName.isEmpty && $0.maneuver != .arrive }
            .max(by: { $0.distanceMeters < $1.distanceMeters })?.streetName ?? ""
        let label = mainRoad.isEmpty ? "Tuyến \(index + 1)" : "Qua \(mainRoad)"

        return NavRoute(
            id: "tomtom_\(index)_\(route.summary.lengthInMeters)_\(route.summary.travelTimeInSeconds)",
            providerName: name,
            routeLabel: label,
            vehicle: vehicle,
            coordinates: coords,
            steps: steps,
            totalDistanceMeters: Double(route.summary.lengthInMeters),
            totalDurationSeconds: totalTime,
            trafficDelaySeconds: delay,
            trafficLevel: trafficLevel,
            hasLiveTraffic: true,
            destinationName: destinationName,
            destinationCoordinate: destination
        )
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
                if d < 2.0 { break }
            }
        }
        return bestIdx
    }

    static func mapManeuver(_ code: String?) -> ManeuverType {
        switch (code ?? "").uppercased() {
        case "DEPART": return .depart
        case "ARRIVE", "ARRIVE_LEFT", "ARRIVE_RIGHT": return .arrive
        case "TURN_LEFT": return .left
        case "BEAR_LEFT", "KEEP_LEFT", "TAKE_EXIT": return .slightLeft
        case "SHARP_LEFT": return .sharpLeft
        case "TURN_RIGHT": return .right
        case "BEAR_RIGHT", "KEEP_RIGHT": return .slightRight
        case "SHARP_RIGHT": return .sharpRight
        case "MAKE_UTURN": return .uTurn
        case "ROUNDABOUT_CROSS", "ROUNDABOUT_RIGHT", "ROUNDABOUT_LEFT", "ROUNDABOUT_BACK": return .roundabout
        case "ENTER_HIGHWAY", "ENTER_MOTORWAY": return .merge
        default: return .straight
        }
    }
}

// MARK: - TomTom Wire Models

private struct TomTomResponse: Decodable {
    struct Route: Decodable {
        struct Summary: Decodable {
            let lengthInMeters: Int
            let travelTimeInSeconds: Int
            let trafficDelayInSeconds: Int?
        }
        struct Leg: Decodable {
            struct Point: Decodable {
                let latitude: Double
                let longitude: Double
            }
            let points: [Point]
        }
        struct Guidance: Decodable {
            struct Instruction: Decodable {
                let routeOffsetInMeters: Int
                let travelTimeInSeconds: Int?
                let point: Leg.Point
                let maneuver: String?
                let message: String?
                let street: String?
            }
            let instructions: [Instruction]
        }
        let summary: Summary
        let legs: [Leg]
        let guidance: Guidance?
    }
    let routes: [Route]
}
