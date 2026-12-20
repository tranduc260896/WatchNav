import Foundation

enum RoutingError: LocalizedError {
    case invalidResponse
    case noRouteFound
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Dữ liệu tuyến đường không hợp lệ."
        case .noRouteFound:
            return "Không tìm thấy đường đi phù hợp."
        case .serverError(let msg):
            return msg
        }
    }
}

/// Pluggable routing interface (mirrors Vietmap's decoupled `Directions` layer).
/// Swap or add `VietmapRoutingProvider` here without changing navigation or watch sync code.
protocol RoutingProvider {
    var name: String { get }
    func calculateRoute(
        from origin: Coordinate,
        to destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) async throws -> NavRoute
}

protocol SearchProvider {
    func search(query: String, near center: Coordinate?) async throws -> [SearchPlace]
    func reverseGeocode(_ coordinate: Coordinate) async -> String
}
