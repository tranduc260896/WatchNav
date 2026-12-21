import Foundation

enum RoutingError: LocalizedError {
    case invalidResponse
    case noRouteFound
    case missingAPIKey(String)
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Dữ liệu tuyến đường không hợp lệ."
        case .noRouteFound:
            return "Không tìm thấy đường đi phù hợp."
        case .missingAPIKey(let provider):
            return "Chưa nhập API key miễn phí cho \(provider) trong Cài đặt."
        case .serverError(let msg):
            return msg
        }
    }
}

/// Pluggable routing interface supporting multiple alternative routes for smart traffic selection.
protocol RoutingProvider {
    var name: String { get }
    var supportsLiveTraffic: Bool { get }
    func calculateRoutes(
        from origin: Coordinate,
        to destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) async throws -> [NavRoute]
}

extension RoutingProvider {
    func calculateRoute(
        from origin: Coordinate,
        to destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) async throws -> NavRoute {
        let routes = try await calculateRoutes(
            from: origin,
            to: destination,
            destinationName: destinationName,
            vehicle: vehicle
        )
        guard let first = routes.first else {
            throw RoutingError.noRouteFound
        }
        return first
    }
}

protocol SearchProvider {
    func search(query: String, near center: Coordinate?) async throws -> [SearchPlace]
    func reverseGeocode(_ coordinate: Coordinate) async -> String
}
