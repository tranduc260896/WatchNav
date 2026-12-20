import Foundation
import SwiftUI
import Combine
import UIKit

enum AppScreenMode: Equatable {
    case idle
    case routePreview
    case navigating
    case arrived
}

@MainActor
final class NavigationViewModel: ObservableObject {
    // MARK: - Published UI State
    @Published var screenMode: AppScreenMode = .idle
    @Published var vehicle: VehicleProfile = .motorcycle {
        didSet {
            UserDefaults.standard.set(vehicle.rawValue, forKey: Keys.vehicle)
            if screenMode == .routePreview, let dest = selectedDestination {
                Task { await calculateRoute(to: dest) }
            }
        }
    }
    @Published var routingEngine: RoutingEnginePreference = .valhalla {
        didSet {
            UserDefaults.standard.set(routingEngine.rawValue, forKey: Keys.routingEngine)
            if screenMode == .routePreview, let dest = selectedDestination {
                Task { await calculateRoute(to: dest) }
            }
        }
    }

    @Published var searchQuery: String = ""
    @Published var searchResults: [SearchPlace] = []
    @Published var recentPlaces: [SearchPlace] = []
    @Published var isSearching: Bool = false

    @Published var selectedDestination: SearchPlace?
    @Published var activeRoute: NavRoute?
    @Published var progress: NavProgress?
    @Published var isLoadingRoute: Bool = false
    @Published var errorMessage: String?
    @Published var statusBanner: String?

    @Published var userCoordinate: Coordinate?
    @Published var simulatedCoordinate: Coordinate?
    @Published var cameraHeading: Double = 0
    @Published var isFollowingUser: Bool = true
    @Published var recenterTrigger: Int = 0
    @Published var isSimulating: Bool = false

    // MARK: - Settings & Watch State
    @Published var voiceEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(voiceEnabled, forKey: Keys.voiceEnabled)
            voiceService.isEnabled = voiceEnabled
        }
    }
    @Published var watchSyncEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(watchSyncEnabled, forKey: Keys.watchSyncEnabled)
            watchCoordinator.isEnabled = watchSyncEnabled
        }
    }
    @Published var stripDiacritics: Bool = false {
        didSet {
            UserDefaults.standard.set(stripDiacritics, forKey: Keys.stripDiacritics)
            watchCoordinator.configuration.stripDiacritics = stripDiacritics
        }
    }
    @Published var showWatchPreview: Bool = true
    @Published var notificationsAuthorized: Bool = false
    @Published var watchSentCount: Int = 0
    @Published var lastWatchMessage: WatchAlertMessage?

    // MARK: - Sheets
    @Published var isSearchSheetPresented: Bool = false
    @Published var isSettingsSheetPresented: Bool = false

    // MARK: - Services
    let locationService = LocationService()
    private let simulator = RouteSimulator()
    private let searchProvider: SearchProvider = AppleSearchProvider()
    private let valhallaRouter: RoutingProvider = ValhallaRoutingProvider()
    private let appleRouter: RoutingProvider = AppleDirectionsProvider()
    private let ancsTransport = ANCSNotificationTransport()
    private let voiceService = VoiceGuidanceService()
    private lazy var watchCoordinator: WatchSyncCoordinator = {
        WatchSyncCoordinator(transport: ancsTransport)
    }()

    private var engine: NavigationEngine?
    private var rerouteTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private var lastSpokenStepIndex: Int?

    // Default fallback coordinate: Ben Thanh Market, HCMC (used only if user runs demo without GPS)
    static let defaultOrigin = Coordinate(lat: 10.7725, lon: 106.6980)

    private enum Keys {
        static let vehicle = "vwn.vehicle"
        static let routingEngine = "vwn.routingEngine"
        static let voiceEnabled = "vwn.voiceEnabled"
        static let watchSyncEnabled = "vwn.watchSyncEnabled"
        static let stripDiacritics = "vwn.stripDiacritics"
        static let recentPlaces = "vwn.recentPlaces"
    }

    init() {
        loadPreferences()
        bindServices()
        locationService.requestPermission()
        locationService.startUpdating()

        Task {
            notificationsAuthorized = await ancsTransport.checkAuthorizationStatus()
        }
    }

    private func loadPreferences() {
        let ud = UserDefaults.standard
        if let raw = ud.string(forKey: Keys.vehicle), let v = VehicleProfile(rawValue: raw) {
            vehicle = v
        }
        if let raw = ud.string(forKey: Keys.routingEngine), let r = RoutingEnginePreference(rawValue: raw) {
            routingEngine = r
        }
        if ud.object(forKey: Keys.voiceEnabled) != nil {
            voiceEnabled = ud.bool(forKey: Keys.voiceEnabled)
        }
        if ud.object(forKey: Keys.watchSyncEnabled) != nil {
            watchSyncEnabled = ud.bool(forKey: Keys.watchSyncEnabled)
        }
        if ud.object(forKey: Keys.stripDiacritics) != nil {
            stripDiacritics = ud.bool(forKey: Keys.stripDiacritics)
        }
        if let data = ud.data(forKey: Keys.recentPlaces),
           let decoded = try? JSONDecoder().decode([SearchPlace].self, from: data) {
            recentPlaces = decoded
        }

        voiceService.isEnabled = voiceEnabled
        watchCoordinator.isEnabled = watchSyncEnabled
        watchCoordinator.configuration.stripDiacritics = stripDiacritics
    }

    private func bindServices() {
        locationService.onLocationUpdate = { [weak self] coord, speed, course in
            Task { @MainActor in
                guard let self else { return }
                self.userCoordinate = coord
                if self.screenMode == .navigating && !self.isSimulating {
                    self.cameraHeading = course
                    self.handleNavigationSample(coord: coord, speedMps: speed)
                }
            }
        }

        watchCoordinator.onMessageSent = { [weak self] message in
            Task { @MainActor in
                self?.lastWatchMessage = message
                self?.watchSentCount += 1
            }
        }

        $searchQuery
            .debounce(for: .milliseconds(350), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] query in
                self?.performSearch(query: query)
            }
            .store(in: &cancellables)
    }

    // MARK: - Search

    private func performSearch(query: String) {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchResults = []
            isSearching = false
            return
        }

        isSearching = true
        searchTask = Task {
            do {
                let results = try await searchProvider.search(query: trimmed, near: userCoordinate)
                if !Task.isCancelled {
                    self.searchResults = results
                    self.isSearching = false
                }
            } catch {
                if !Task.isCancelled {
                    self.searchResults = []
                    self.isSearching = false
                }
            }
        }
    }

    func selectPlace(_ place: SearchPlace) {
        isSearchSheetPresented = false
        saveRecent(place)
        selectedDestination = place
        Task {
            await calculateRoute(to: place)
        }
    }

    func selectMapCoordinate(_ coordinate: Coordinate) {
        guard screenMode == .idle || screenMode == .routePreview else { return }
        Task {
            let name = await searchProvider.reverseGeocode(coordinate)
            let place = SearchPlace(title: name, subtitle: "Điểm ghim trên bản đồ", coordinate: coordinate)
            selectedDestination = place
            await calculateRoute(to: place)
        }
    }

    private func saveRecent(_ place: SearchPlace) {
        var updated = recentPlaces.filter { $0.title != place.title }
        updated.insert(place, at: 0)
        recentPlaces = Array(updated.prefix(8))
        if let data = try? JSONEncoder().encode(recentPlaces) {
            UserDefaults.standard.set(data, forKey: Keys.recentPlaces)
        }
    }

    // MARK: - Routing

    func calculateRoute(to destination: SearchPlace, customOrigin: Coordinate? = nil) async {
        let origin = customOrigin ?? userCoordinate ?? Self.defaultOrigin
        isLoadingRoute = true
        errorMessage = nil

        if customOrigin == nil && userCoordinate == nil {
            showTransientStatus("Chưa có GPS — đang lấy điểm xuất phát mẫu (Chợ Bến Thành).")
        }

        do {
            let route = try await fetchRouteWithFallback(
                from: origin,
                to: destination.coordinate,
                destinationName: destination.title,
                vehicle: vehicle
            )
            activeRoute = route
            screenMode = .routePreview
            isLoadingRoute = false
            recenterTrigger += 1
        } catch {
            isLoadingRoute = false
            errorMessage = "Không thể tìm đường: \(error.localizedDescription)"
        }
    }

    private func fetchRouteWithFallback(
        from origin: Coordinate,
        to destination: Coordinate,
        destinationName: String,
        vehicle: VehicleProfile
    ) async throws -> NavRoute {
        switch routingEngine {
        case .valhalla:
            do {
                return try await valhallaRouter.calculateRoute(
                    from: origin,
                    to: destination,
                    destinationName: destinationName,
                    vehicle: vehicle
                )
            } catch {
                // Automatic fallback to Apple Maps so user is never stranded on the road
                let fallback = try await appleRouter.calculateRoute(
                    from: origin,
                    to: destination,
                    destinationName: destinationName,
                    vehicle: vehicle
                )
                showTransientStatus("Valhalla bận — đã tự chuyển sang Apple Maps.")
                return fallback
            }
        case .apple:
            return try await appleRouter.calculateRoute(
                from: origin,
                to: destination,
                destinationName: destinationName,
                vehicle: vehicle
            )
        }
    }

    func clearRoute() {
        stopNavigation()
        selectedDestination = nil
        activeRoute = nil
        screenMode = .idle
        recenterTrigger += 1
    }

    // MARK: - Navigation Lifecycle

    func startNavigation(simulated: Bool) {
        guard let route = activeRoute else { return }

        Task {
            if watchSyncEnabled && !notificationsAuthorized {
                notificationsAuthorized = await ancsTransport.requestAuthorization()
            }
        }

        isSimulating = simulated
        simulatedCoordinate = nil
        screenMode = .navigating
        isFollowingUser = true
        lastSpokenStepIndex = nil
        watchSentCount = 0
        lastWatchMessage = nil
        watchCoordinator.reset()

        engine = NavigationEngine(route: route)
        voiceService.activateAudioSession()
        UIApplication.shared.isIdleTimerDisabled = true

        if simulated {
            simulator.start(route: route) { [weak self] coord, speed, bearing in
                Task { @MainActor in
                    guard let self, self.screenMode == .navigating else { return }
                    self.simulatedCoordinate = coord
                    self.cameraHeading = bearing
                    self.handleNavigationSample(coord: coord, speedMps: speed)
                }
            }
        } else {
            locationService.requestPermission()
            locationService.setBackgroundNavigation(true)
            locationService.startUpdating()
            if let current = userCoordinate {
                handleNavigationSample(coord: current, speedMps: locationService.speedMps)
            }
        }
    }

    func stopNavigation() {
        simulator.stop()
        rerouteTask?.cancel()
        rerouteTask = nil
        engine = nil
        progress = nil
        isSimulating = false
        simulatedCoordinate = nil
        lastSpokenStepIndex = nil

        locationService.setBackgroundNavigation(false)
        watchCoordinator.stopSession()
        voiceService.deactivateAudioSession()
        UIApplication.shared.isIdleTimerDisabled = false

        if activeRoute != nil {
            screenMode = .routePreview
        } else {
            screenMode = .idle
        }
        recenterTrigger += 1
    }

    func recenter() {
        isFollowingUser = true
        recenterTrigger += 1
    }

    // MARK: - Core Sample Handling

    private func handleNavigationSample(coord: Coordinate, speedMps: Double) {
        guard let engine else { return }
        let (newProgress, shouldReroute) = engine.processLocation(coord, speedMps: speedMps)
        progress = newProgress

        let sentMsg = watchCoordinator.evaluate(newProgress)

        // Voice guidance
        if newProgress.status == .arrived {
            voiceService.speak("Bạn đã đến \(activeRoute?.destinationName ?? "điểm đích").")
            screenMode = .arrived
            simulator.stop()
            locationService.setBackgroundNavigation(false)
            UIApplication.shared.isIdleTimerDisabled = false
            return
        }

        if let sentMsg, voiceEnabled {
            if newProgress.status == .rerouting {
                voiceService.speak("Bạn đã đi lệch tuyến, đang tìm lại đường.")
            } else if lastSpokenStepIndex != newProgress.displayStepIndex || sentMsg.isUrgent {
                lastSpokenStepIndex = newProgress.displayStepIndex
                let distText = NavFormatters.distance(newProgress.distanceToNextTurnMeters)
                let instruction = newProgress.verbalInstruction ?? newProgress.displayInstruction
                if newProgress.distanceToNextTurnMeters >= 40 {
                    voiceService.speak("Còn \(distText), \(instruction)")
                } else {
                    voiceService.speak(instruction)
                }
            }
        }

        if shouldReroute && !isSimulating {
            triggerReroute(from: coord)
        }
    }

    private func triggerReroute(from origin: Coordinate) {
        guard rerouteTask == nil, let route = activeRoute else { return }
        engine?.markRerouteTriggered()

        rerouteTask = Task {
            defer { self.rerouteTask = nil }
            do {
                let newRoute = try await fetchRouteWithFallback(
                    from: origin,
                    to: route.destinationCoordinate,
                    destinationName: route.destinationName,
                    vehicle: route.vehicle
                )
                guard !Task.isCancelled, self.screenMode == .navigating else { return }
                self.activeRoute = newRoute
                self.engine?.updateRoute(newRoute)
                self.watchCoordinator.reset()
                self.recenterTrigger += 1
            } catch {
                // Keep trying on next cooldown if network is briefly unavailable
            }
        }
    }

    // MARK: - Helpers

    func requestNotificationPermissionAndTest() {
        Task {
            let granted = await ancsTransport.requestAuthorization()
            notificationsAuthorized = granted
            if granted {
                ancsTransport.sendTestNotification(delaySeconds: 3.0)
                showTransientStatus("Đã hẹn gửi thử sau 3 giây — hãy khóa màn hình iPhone để xem GT 4 rung!")
            } else {
                errorMessage = "Bạn chưa bật quyền Thông báo. Vào Cài đặt iPhone → VietWatchNav → Thông báo để bật."
            }
        }
    }

    func startQuickDemo() {
        let demoDest = SearchPlace(
            title: "Nhà thờ Đức Bà Sài Gòn",
            subtitle: "01 Công xã Paris, Q.1, TP.HCM",
            coordinate: Coordinate(lat: 10.7798, lon: 106.6990)
        )
        selectedDestination = demoDest
        Task {
            await calculateRoute(to: demoDest, customOrigin: Self.defaultOrigin)
            if activeRoute != nil {
                startNavigation(simulated: true)
            }
        }
    }

    private func showTransientStatus(_ message: String) {
        statusBanner = message
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if self.statusBanner == message {
                self.statusBanner = nil
            }
        }
    }
}
