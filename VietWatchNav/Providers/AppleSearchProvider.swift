import Foundation
import MapKit
import CoreLocation

/// 100% free, zero-API-key place search powered by Apple's built-in MapKit.
final class AppleSearchProvider: SearchProvider {
    private let geocoder = CLGeocoder()

    func search(query: String, near center: Coordinate?) async throws -> [SearchPlace] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        if let center {
            request.region = MKCoordinateRegion(
                center: center.clCoordinate,
                latitudinalMeters: 30_000,
                longitudinalMeters: 30_000
            )
        } else {
            // Default bias: Vietnam
            request.region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 16.0471, longitude: 108.2068),
                span: MKCoordinateSpan(latitudeDelta: 15.0, longitudeDelta: 10.0)
            )
        }

        let response = try await MKLocalSearch(request: request).start()
        return response.mapItems.prefix(12).enumerated().map { idx, item in
            let name = item.name ?? trimmed
            let subtitle = formatPlacemark(item.placemark)
            let coord = Coordinate(item.placemark.coordinate)
            return SearchPlace(
                id: "\(idx)_\(coord.lat)_\(coord.lon)",
                title: name,
                subtitle: subtitle,
                coordinate: coord
            )
        }
    }

    func reverseGeocode(_ coordinate: Coordinate) async -> String {
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(coordinate.clLocation)
            if let pm = placemarks.first {
                let parts = [pm.name, pm.subLocality, pm.locality].compactMap { $0 }.filter { !$0.isEmpty }
                if !parts.isEmpty {
                    return parts.joined(separator: ", ")
                }
            }
        } catch {
            // Ignore geocoding errors and fall back to coordinates
        }
        return String(format: "%.5f, %.5f", coordinate.lat, coordinate.lon)
    }

    private func formatPlacemark(_ pm: MKPlacemark) -> String {
        var parts: [String] = []
        if let sub = pm.subThoroughfare, let road = pm.thoroughfare {
            parts.append("\(sub) \(road)")
        } else if let road = pm.thoroughfare {
            parts.append(road)
        }
        if let ward = pm.subLocality, !ward.isEmpty {
            parts.append(ward)
        }
        if let city = pm.locality, !city.isEmpty {
            parts.append(city)
        } else if let admin = pm.administrativeArea, !admin.isEmpty {
            parts.append(admin)
        }
        return parts.joined(separator: ", ")
    }
}
