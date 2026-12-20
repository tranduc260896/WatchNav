import Foundation
import CoreLocation

// MARK: - Coordinate

struct Coordinate: Codable, Equatable, Hashable, Sendable {
    let lat: Double
    let lon: Double

    init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.lat = coordinate.latitude
        self.lon = coordinate.longitude
    }

    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var clLocation: CLLocation {
        CLLocation(latitude: lat, longitude: lon)
    }
}

// MARK: - Vehicle Profile

enum VehicleProfile: String, CaseIterable, Identifiable, Codable, Sendable {
    case motorcycle
    case car
    case walk

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .motorcycle: return "Xe máy"
        case .car: return "Ô tô"
        case .walk: return "Đi bộ"
        }
    }

    var sfSymbol: String {
        switch self {
        case .motorcycle: return "scooter"
        case .car: return "car.fill"
        case .walk: return "figure.walk"
        }
    }

    var valhallaCosting: String {
        switch self {
        case .motorcycle: return "motorcycle"
        case .car: return "auto"
        case .walk: return "pedestrian"
        }
    }

    var defaultSimulationSpeedMps: Double {
        switch self {
        case .motorcycle: return 11.0 // ~40 km/h
        case .car: return 13.9        // ~50 km/h
        case .walk: return 2.5        // ~9 km/h (fast sim)
        }
    }
}

// MARK: - Maneuver Type

enum ManeuverType: Int, Codable, Equatable, Sendable {
    case straight = 0
    case slightLeft = 1
    case left = 2
    case sharpLeft = 3
    case slightRight = 4
    case right = 5
    case sharpRight = 6
    case uTurn = 7
    case roundabout = 8
    case merge = 9
    case arrive = 10
    case depart = 11

    var sfSymbol: String {
        switch self {
        case .straight: return "arrow.up"
        case .slightLeft: return "arrow.up.left"
        case .left: return "arrow.turn.up.left"
        case .sharpLeft: return "arrow.uturn.left"
        case .slightRight: return "arrow.up.right"
        case .right: return "arrow.turn.up.right"
        case .sharpRight: return "arrow.uturn.right"
        case .uTurn: return "arrow.uturn.down"
        case .roundabout: return "arrow.triangle.2.circlepath"
        case .merge: return "arrow.merge"
        case .arrive: return "flag.checkered"
        case .depart: return "location.north.fill"
        }
    }

    /// Plain crisp Unicode symbol that renders reliably on Huawei Watch GT 4 (LiteOS)
    var watchSymbol: String {
        switch self {
        case .straight: return "↑"
        case .slightLeft: return "↖"
        case .left: return "←"
        case .sharpLeft: return "↙"
        case .slightRight: return "↗"
        case .right: return "→"
        case .sharpRight: return "↘"
        case .uTurn: return "↺"
        case .roundabout: return "⟳"
        case .merge: return "↑"
        case .arrive: return "★"
        case .depart: return "↑"
        }
    }

    var shortLabel: String {
        switch self {
        case .straight: return "Đi thẳng"
        case .slightLeft: return "Chếch trái"
        case .left: return "Rẽ trái"
        case .sharpLeft: return "Rẽ gắt trái"
        case .slightRight: return "Chếch phải"
        case .right: return "Rẽ phải"
        case .sharpRight: return "Rẽ gắt phải"
        case .uTurn: return "Quay đầu"
        case .roundabout: return "Vòng xuyến"
        case .merge: return "Nhập làn"
        case .arrive: return "Đến nơi"
        case .depart: return "Xuất phát"
        }
    }
}

// MARK: - Search Result

struct SearchPlace: Identifiable, Equatable, Codable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let coordinate: Coordinate

    init(id: String = UUID().uuidString, title: String, subtitle: String, coordinate: Coordinate) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.coordinate = coordinate
    }
}

// MARK: - Route Models

struct RouteStep: Identifiable, Equatable, Sendable {
    let id: Int
    let maneuver: ManeuverType
    let instruction: String
    let verbalInstruction: String?
    let streetName: String
    let distanceMeters: Double
    let durationSeconds: Double
    let startShapeIndex: Int
    let endShapeIndex: Int
    let maneuverCoordinate: Coordinate
}

struct NavRoute: Equatable, Sendable {
    let providerName: String
    let vehicle: VehicleProfile
    let coordinates: [Coordinate]
    let steps: [RouteStep]
    let totalDistanceMeters: Double
    let totalDurationSeconds: Double
    let destinationName: String
    let destinationCoordinate: Coordinate
}

// MARK: - Navigation State & Progress

enum NavStatus: Int, Codable, Equatable, Sendable {
    case idle = 0
    case navigating = 1
    case rerouting = 2
    case arrived = 3
}

struct NavProgress: Equatable, Sendable {
    let status: NavStatus
    let currentStepIndex: Int
    let displayStepIndex: Int
    let displayManeuver: ManeuverType
    let displayTitle: String
    let displayStreet: String
    let displayInstruction: String
    let verbalInstruction: String?
    let distanceToNextTurnMeters: Double
    let totalRemainingMeters: Double
    let totalRemainingSeconds: Double
    let eta: Date
    let speedKmh: Double
    let snappedCoordinate: Coordinate
    let isOffRoute: Bool
}

// MARK: - Compact Watch Payload (Phase 1 & Phase 2 BLE-ready)

struct NavPacket: Codable, Equatable, Sendable {
    let t: String       // "nav" | "stop" | "ping"
    let st: Int         // NavStatus.rawValue
    let ic: Int         // ManeuverType.rawValue
    let d: Int          // distance to next turn (meters)
    let rd: String      // road/street name (shortened)
    let td: Int         // total remaining distance (meters)
    let eta: String     // "HH:mm"
    let spd: Int        // speed km/h
    let vib: Int        // 0 = none, 1 = prepare, 2 = turn now

    static func stop() -> NavPacket {
        NavPacket(t: "stop", st: NavStatus.idle.rawValue, ic: 0, d: 0, rd: "", td: 0, eta: "--:--", spd: 0, vib: 0)
    }
}

// MARK: - Routing Engine Preference

enum RoutingEnginePreference: String, CaseIterable, Identifiable, Codable {
    case valhalla = "valhalla"
    case apple = "apple"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .valhalla: return "Valhalla OSM (Xe máy/Ô tô - Free)"
        case .apple: return "Apple Maps (Dự phòng - Free)"
        }
    }
}
