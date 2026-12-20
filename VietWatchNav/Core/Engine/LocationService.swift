import Foundation
import CoreLocation
import Combine

/// Wraps CLLocationManager with background navigation support (keeps updating GPS when iPhone is locked).
final class LocationService: NSObject, ObservableObject {
    @Published private(set) var currentCoordinate: Coordinate?
    @Published private(set) var speedMps: Double = 0
    @Published private(set) var courseDegrees: Double = 0
    @Published private(set) var headingDegrees: Double = 0
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined

    var onLocationUpdate: ((Coordinate, Double, Double) -> Void)?

    private let manager = CLLocationManager()
    private var isBackgroundNavigationActive = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 2.0
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
        authorizationStatus = manager.authorizationStatus
    }

    func requestPermission() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            manager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    func startUpdating() {
        manager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
    }

    func stopUpdating() {
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
    }

    func setBackgroundNavigation(_ enabled: Bool) {
        isBackgroundNavigationActive = enabled
        let status = manager.authorizationStatus
        let hasAuth = status == .authorizedAlways || status == .authorizedWhenInUse
        manager.allowsBackgroundLocationUpdates = enabled && hasAuth
        manager.showsBackgroundLocationIndicator = enabled && hasAuth
    }
}

extension LocationService: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
                self.startUpdating()
                if self.isBackgroundNavigationActive {
                    self.setBackgroundNavigation(true)
                }
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last, loc.horizontalAccuracy >= 0, loc.horizontalAccuracy <= 100 else {
            return
        }
        let coord = Coordinate(loc.coordinate)
        let spd = max(0.0, loc.speed)
        let course = loc.course >= 0 ? loc.course : self.courseDegrees

        DispatchQueue.main.async {
            self.currentCoordinate = coord
            self.speedMps = spd
            self.courseDegrees = course
            self.onLocationUpdate?(coord, spd, course)
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        let deg = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        DispatchQueue.main.async {
            self.headingDegrees = deg
        }
    }
}

/// Simulates driving along a route so the user can test turn-by-turn & Huawei Watch GT 4 alerts at their desk!
final class RouteSimulator {
    private var timer: Timer?
    private var traveledMeters: Double = 0
    private var cumulative: [Double] = []
    private var route: NavRoute?
    private var speedMps: Double = 11.0
    private var onTick: ((Coordinate, Double, Double) -> Void)?

    var isRunning: Bool { timer != nil }

    func start(route: NavRoute, speedMps: Double? = nil, onTick: @escaping (Coordinate, Double, Double) -> Void) {
        stop()
        self.route = route
        self.cumulative = GeoMath.cumulativeDistances(for: route.coordinates)
        self.traveledMeters = 0
        self.speedMps = speedMps ?? route.vehicle.defaultSimulationSpeedMps
        self.onTick = onTick

        // Emit initial point immediately
        emitCurrent()

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.traveledMeters += self.speedMps
            self.emitCurrent()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func emitCurrent() {
        guard let route,
              let sample = GeoMath.coordinate(atDistance: traveledMeters, along: route.coordinates, cumulativeDistances: cumulative) else {
            stop()
            return
        }
        onTick?(sample.coord, speedMps, sample.bearing)
        if let total = cumulative.last, traveledMeters >= total {
            stop()
        }
    }
}
