import Foundation

/// 100% free, zero-API-key routing via public FOSSGIS Valhalla (OpenStreetMap).
/// Supports native `motorcycle`, `auto`, and `pedestrian` routing with Vietnamese (`vi-VN`) instructions + alternates.
final class ValhallaRoutingProvider: RoutingProvider {
    let name = "Valhalla OSM"
    let supportsLiveTraffic = false
    private let endpoint = URL(string: "https://valhalla1.openstreetmap.de/route")!
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func calculateRoutes(
        from origin: Coordinate,
        to destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) async throws -> [NavRoute] {
        let payload = ValhallaRequest(
            locations: [
                .init(lat: origin.lat, lon: origin.lon),
                .init(lat: destination.lat, lon: destination.lon)
            ],
            costing: vehicle.valhallaCosting,
            alternates: 2,
            directions_options: .init(units: "kilometers", language: "vi-VN")
        )

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 12.0
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("VietWatchNav/1.1 (iOS personal navigation)", forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw RoutingError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            if let errObj = try? JSONDecoder().decode(ValhallaErrorResponse.self, from: data),
               let msg = errObj.error {
                throw RoutingError.serverError(msg)
            }
            throw RoutingError.serverError("Valhalla HTTP \(http.statusCode)")
        }

        let decoded = try JSONDecoder().decode(ValhallaResponse.self, from: data)
        var trips: [ValhallaResponse.Trip] = [decoded.trip]
        if let alts = decoded.alternates {
            trips.append(contentsOf: alts.map(\.trip))
        }

        let routes: [NavRoute] = trips.enumerated().compactMap { idx, trip in
            convertTrip(trip, index: idx, destination: destination, destinationName: destinationName, vehicle: vehicle)
        }

        guard !routes.isEmpty else {
            throw RoutingError.noRouteFound
        }
        return routes
    }

    private func convertTrip(
        _ trip: ValhallaResponse.Trip,
        index: Int,
        destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) -> NavRoute? {
        guard let leg = trip.legs.first else { return nil }
        let coords = PolylineDecoder.decode(leg.shape, precision: 6)
        guard coords.count >= 2 else { return nil }

        let steps: [RouteStep] = leg.maneuvers.enumerated().map { idx, m in
            let safeStart = min(max(0, m.begin_shape_index), coords.count - 1)
            let safeEnd = min(max(safeStart, m.end_shape_index), coords.count - 1)
            let street = cleanStreetName(m.street_names)
            let verbal = m.verbal_transition_alert_instruction
                ?? m.verbal_pre_transition_instruction
                ?? m.instruction
            return RouteStep(
                id: idx,
                maneuver: Self.mapManeuverType(m.type),
                instruction: m.instruction,
                verbalInstruction: verbal,
                streetName: street,
                distanceMeters: m.length * 1000.0,
                durationSeconds: m.time,
                startShapeIndex: safeStart,
                endShapeIndex: safeEnd,
                maneuverCoordinate: coords[safeStart]
            )
        }

        let mainRoad = steps
            .filter { !$0.streetName.isEmpty }
            .max(by: { $0.distanceMeters < $1.distanceMeters })?.streetName ?? ""
        let label = mainRoad.isEmpty ? "Đường xe máy \(index + 1)" : "Qua \(mainRoad)"

        return NavRoute(
            id: "valhalla_\(index)_\(Int(leg.summary.length * 1000))_\(Int(leg.summary.time))",
            providerName: name,
            routeLabel: label,
            vehicle: vehicle,
            coordinates: coords,
            steps: steps,
            totalDistanceMeters: leg.summary.length * 1000.0,
            totalDurationSeconds: leg.summary.time,
            trafficDelaySeconds: nil,
            trafficLevel: .unknown,
            hasLiveTraffic: false,
            destinationName: destinationName,
            destinationCoordinate: destination
        )
    }

    private func cleanStreetName(_ names: [String]?) -> String {
        guard let names, let first = names.first, !first.isEmpty else { return "" }
        return first
    }

    static func mapManeuverType(_ code: Int) -> ManeuverType {
        switch code {
        case 1, 2, 3: return .depart
        case 4, 5, 6: return .arrive
        case 7, 8, 17, 22: return .straight
        case 9, 18, 20, 23: return .slightRight
        case 10: return .right
        case 11: return .sharpRight
        case 12, 13: return .uTurn
        case 14: return .sharpLeft
        case 15: return .left
        case 16, 19, 21, 24: return .slightLeft
        case 25: return .merge
        case 26, 27: return .roundabout
        default: return .straight
        }
    }
}

// MARK: - Valhalla Wire Models

private struct ValhallaRequest: Encodable {
    struct Location: Encodable {
        let lat: Double
        let lon: Double
    }
    struct DirectionsOptions: Encodable {
        let units: String
        let language: String
    }
    let locations: [Location]
    let costing: String
    let alternates: Int
    let directions_options: DirectionsOptions
}

private struct ValhallaErrorResponse: Decodable {
    let error: String?
}

private struct ValhallaResponse: Decodable {
    struct AlternateWrapper: Decodable {
        let trip: Trip
    }
    struct Trip: Decodable {
        struct Leg: Decodable {
            struct Summary: Decodable {
                let length: Double
                let time: Double
            }
            struct Maneuver: Decodable {
                let type: Int
                let instruction: String
                let verbal_transition_alert_instruction: String?
                let verbal_pre_transition_instruction: String?
                let street_names: [String]?
                let length: Double
                let time: Double
                let begin_shape_index: Int
                let end_shape_index: Int
            }
            let summary: Summary
            let maneuvers: [Maneuver]
            let shape: String
        }
        let legs: [Leg]
    }
    let trip: Trip
    let alternates: [AlternateWrapper]?
}
