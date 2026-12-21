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

    var tomtomTravelMode: String {
        switch self {
        case .motorcycle: return "motorcycle"
        case .car: return "car"
        case .walk: return "pedestrian"
        }
    }

    var defaultSimulationSpeedMps: Double {
        switch self {
        case .motorcycle: return 11.0 // ~40 km/h
        case .car: return 13.9        // ~50 km/h
        case .walk: return 2.5        // ~9 km/h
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

// MARK: - Traffic Level

enum TrafficLevel: String, Codable, Equatable, Sendable {
    case smooth
    case moderate
    case heavy
    case unknown

    var label: String {
        switch self {
        case .smooth: return "Thông thoáng"
        case .moderate: return "Đông vừa"
        case .heavy: return "Có kẹt xe"
        case .unknown: return "Không rõ mật độ"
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

struct NavRoute: Identifiable, Equatable, Sendable {
    let id: String
    let providerName: String
    let routeLabel: String
    let vehicle: VehicleProfile
    let coordinates: [Coordinate]
    let steps: [RouteStep]
    let totalDistanceMeters: Double
    let totalDurationSeconds: Double
    let trafficDelaySeconds: Double?
    let trafficLevel: TrafficLevel
    let hasLiveTraffic: Bool
    let isRecommended: Bool
    let destinationName: String
    let destinationCoordinate: Coordinate

    init(
        id: String = UUID().uuidString,
        providerName: String,
        routeLabel: String = "",
        vehicle: VehicleProfile,
        coordinates: [Coordinate],
        steps: [RouteStep],
        totalDistanceMeters: Double,
        totalDurationSeconds: Double,
        trafficDelaySeconds: Double? = nil,
        trafficLevel: TrafficLevel = .unknown,
        hasLiveTraffic: Bool = false,
        isRecommended: Bool = false,
        destinationName: String,
        destinationCoordinate: Coordinate
    ) {
        self.id = id
        self.providerName = providerName
        self.routeLabel = routeLabel
        self.vehicle = vehicle
        self.coordinates = coordinates
        self.steps = steps
        self.totalDistanceMeters = totalDistanceMeters
        self.totalDurationSeconds = totalDurationSeconds
        self.trafficDelaySeconds = trafficDelaySeconds
        self.trafficLevel = trafficLevel
        self.hasLiveTraffic = hasLiveTraffic
        self.isRecommended = isRecommended
        self.destinationName = destinationName
        self.destinationCoordinate = destinationCoordinate
    }

    var averageSpeedKmh: Double {
        guard totalDurationSeconds > 1 else { return 0 }
        return (totalDistanceMeters / totalDurationSeconds) * 3.6
    }

    func withRecommendation(_ recommended: Bool) -> NavRoute {
        NavRoute(
            id: id,
            providerName: providerName,
            routeLabel: routeLabel,
            vehicle: vehicle,
            coordinates: coordinates,
            steps: steps,
            totalDistanceMeters: totalDistanceMeters,
            totalDurationSeconds: totalDurationSeconds,
            trafficDelaySeconds: trafficDelaySeconds,
            trafficLevel: trafficLevel,
            hasLiveTraffic: hasLiveTraffic,
            isRecommended: recommended,
            destinationName: destinationName,
            destinationCoordinate: destinationCoordinate
        )
    }
}

// MARK: - Mini-Map Snapshot (Heading-Up 240x240 Canvas Space for Watch GT 4 & iPhone Preview)

struct MiniMapPoint: Codable, Equatable, Sendable {
    let x: Int
    let y: Int
}

struct MiniMapSnapshot: Codable, Equatable, Sendable {
    /// Canvas dimension (square 240x240px fits cleanly inside GT 4's 466x466 circular screen without OOM).
    let size: Int
    /// User's fixed anchor point in canvas coordinates (heading always points UP).
    let userPoint: MiniMapPoint
    /// Simplified upcoming route polyline in heading-up canvas coordinates (<= 22 points).
    let points: [MiniMapPoint]
    /// Next turn location projected onto the mini-map canvas (if visible within range).
    let nextTurnPoint: MiniMapPoint?
    /// Map radius in meters represented by half the canvas.
    let rangeMeters: Int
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

// MARK: - Compact Watch Payload (Phase 1 ANCS & Phase 2 BLE P2P < 1 KB)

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
    /// Compact flat [x0, y0, x1, y1, ...] vector mini-map points in 0..240 canvas space for Watch GT 4 <canvas>
    let pts: [Int]?
    /// Next turn [x, y] on the mini-map canvas
    let tn: [Int]?

    init(
        t: String,
        st: Int,
        ic: Int,
        d: Int,
        rd: String,
        td: Int,
        eta: String,
        spd: Int,
        vib: Int,
        pts: [Int]? = nil,
        tn: [Int]? = nil
    ) {
        self.t = t
        self.st = st
        self.ic = ic
        self.d = d
        self.rd = rd
        self.td = td
        self.eta = eta
        self.spd = spd
        self.vib = vib
        self.pts = pts
        self.tn = tn
    }

    static func stop() -> NavPacket {
        NavPacket(t: "stop", st: NavStatus.idle.rawValue, ic: 0, d: 0, rd: "", td: 0, eta: "--:--", spd: 0, vib: 0)
    }
}

// MARK: - Routing Engine Preference

enum RoutingEnginePreference: String, CaseIterable, Identifiable, Codable {
    case smartTraffic = "smartTraffic"
    case valhalla = "valhalla"
    case apple = "apple"
    case tomtom = "tomtom"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .smartTraffic: return "Thông minh né kẹt xe (Khuyên dùng)"
        case .valhalla: return "Valhalla OSM (Xe máy/Hẻm - Free)"
        case .apple: return "Apple Maps (Kẹt xe trực tiếp - Free)"
        case .tomtom: return "TomTom Traffic (Cần API key Free)"
        }
    }
}
