import Foundation

enum PolylineDecoder {
    /// Decodes an encoded polyline string into coordinates.
    /// - Parameters:
    ///   - encoded: The encoded polyline string.
    ///   - precision: 6 for Valhalla (`polyline6`), 5 for Google/OSRM/Vietmap (`polyline5`).
    static func decode(_ encoded: String, precision: Int = 6) -> [Coordinate] {
        var coordinates: [Coordinate] = []
        let bytes = Array(encoded.utf8)
        let factor = pow(10.0, Double(precision))

        var index = 0
        var lat = 0
        var lon = 0

        while index < bytes.count {
            guard let dLat = decodeComponent(bytes: bytes, index: &index),
                  let dLon = decodeComponent(bytes: bytes, index: &index) else {
                break
            }
            lat += dLat
            lon += dLon
            coordinates.append(Coordinate(lat: Double(lat) / factor, lon: Double(lon) / factor))
        }

        return coordinates
    }

    private static func decodeComponent(bytes: [UInt8], index: inout Int) -> Int? {
        var result = 0
        var shift = 0

        while index < bytes.count {
            let byte = Int(bytes[index]) - 63
            index += 1
            if byte < 0 { return nil }
            result |= (byte & 0x1F) << shift
            shift += 5
            if byte < 0x20 {
                return (result & 1) != 0 ? ~(result >> 1) : (result >> 1)
            }
        }
        return nil
    }
}
