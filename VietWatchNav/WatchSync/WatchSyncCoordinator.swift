import Foundation

/// Decides *when* to push navigation updates to the watch and builds compact `WatchAlertMessage` payloads
/// (including vector mini-map coordinates for Phase 2 Watch GT 4 `<canvas>`).
final class WatchSyncCoordinator {
    struct Configuration {
        let milestones: [Double]
        let minimumCooldownSeconds: TimeInterval
        var stripDiacritics: Bool

        static let `default` = Configuration(
            milestones: [500, 250, 120, 50, 20],
            minimumCooldownSeconds: 2.5,
            stripDiacritics: false
        )
    }

    private let transport: WatchTransport
    var configuration: Configuration
    var isEnabled: Bool = true

    private var lastAnnouncedStepIndex: Int?
    private var announcedMilestonesForStep: Set<Int> = []
    private var lastSentDate: Date?
    private var lastSentStatus: NavStatus = .idle

    private(set) var sentCount: Int = 0
    private(set) var lastMessage: WatchAlertMessage?

    var onMessageSent: ((WatchAlertMessage) -> Void)?

    init(transport: WatchTransport, configuration: Configuration = .default) {
        self.transport = transport
        self.configuration = configuration
    }

    func reset() {
        lastAnnouncedStepIndex = nil
        announcedMilestonesForStep.removeAll()
        lastSentDate = nil
        lastSentStatus = .idle
        sentCount = 0
        lastMessage = nil
    }

    func stopSession() {
        reset()
        transport.sendStop()
    }

    /// Sends a one-off smart traffic alert to the watch when a faster less-congested route is found mid-trip.
    func sendFasterRouteAlert(savedMinutes: Int, routeLabel: String, now: Date = Date()) {
        guard isEnabled else { return }
        let packet = NavPacket(
            t: "nav",
            st: NavStatus.navigating.rawValue,
            ic: ManeuverType.straight.rawValue,
            d: 0,
            rd: formatText(routeLabel),
            td: 0,
            eta: "--:--",
            spd: 0,
            vib: 1
        )
        let msg = WatchAlertMessage(
            title: formatText("⚡ Đường né kẹt nhanh hơn \(savedMinutes)p"),
            subtitle: "",
            body: formatText("\(routeLabel) • Mở iPhone để đổi tuyến"),
            packet: packet,
            isUrgent: true,
            timestamp: now
        )
        sentCount += 1
        lastMessage = msg
        transport.send(msg)
        onMessageSent?(msg)
    }

    @discardableResult
    func evaluate(
        _ progress: NavProgress,
        miniMap: MiniMapSnapshot? = nil,
        now: Date = Date()
    ) -> WatchAlertMessage? {
        guard isEnabled else { return nil }

        // 1. Arrival (send once)
        if progress.status == .arrived {
            guard lastSentStatus != .arrived else { return nil }
            let msg = buildMessage(from: progress, miniMap: miniMap, vibrateLevel: 2, isUrgent: true, now: now)
            dispatch(msg, status: .arrived, now: now)
            return msg
        }

        // 2. Rerouting (send once when entering rerouting)
        if progress.status == .rerouting {
            guard lastSentStatus != .rerouting else { return nil }
            let packet = NavPacket(
                t: "nav",
                st: NavStatus.rerouting.rawValue,
                ic: ManeuverType.straight.rawValue,
                d: 0,
                rd: formatText("Dang tim lai duong"),
                td: Int(progress.totalRemainingMeters.rounded()),
                eta: NavFormatters.etaString(progress.eta),
                spd: Int(progress.speedKmh.rounded()),
                vib: 1
            )
            let msg = WatchAlertMessage(
                title: formatText("⟳ Đang tìm lại đường..."),
                subtitle: "",
                body: formatText("Vui lòng chờ trong giây lát"),
                packet: packet,
                isUrgent: true,
                timestamp: now
            )
            dispatch(msg, status: .rerouting, now: now)
            return msg
        }

        // 3. Normal navigating: check step change or milestone crossing
        let isNewStep = (lastAnnouncedStepIndex != progress.displayStepIndex)
        let isReturningFromReroute = (lastSentStatus == .rerouting)

        if isNewStep || isReturningFromReroute {
            lastAnnouncedStepIndex = progress.displayStepIndex
            announcedMilestonesForStep.removeAll()

            for m in configuration.milestones where m > progress.distanceToNextTurnMeters {
                announcedMilestonesForStep.insert(Int(m))
            }

            let vib = progress.distanceToNextTurnMeters <= 60 ? 2 : 1
            let msg = buildMessage(from: progress, miniMap: miniMap, vibrateLevel: vib, isUrgent: true, now: now)
            dispatch(msg, status: .navigating, now: now)
            return msg
        }

        if let lastSentDate, now.timeIntervalSince(lastSentDate) < configuration.minimumCooldownSeconds {
            return nil
        }

        let dist = progress.distanceToNextTurnMeters
        let crossed = configuration.milestones
            .filter { dist <= $0 && !announcedMilestonesForStep.contains(Int($0)) }
            .min()

        guard let hitMilestone = crossed else { return nil }

        for m in configuration.milestones where m >= hitMilestone {
            announcedMilestonesForStep.insert(Int(m))
        }

        let isImmediate = hitMilestone <= 60
        let msg = buildMessage(
            from: progress,
            miniMap: miniMap,
            vibrateLevel: isImmediate ? 2 : 1,
            isUrgent: isImmediate || hitMilestone <= 150,
            now: now
        )
        dispatch(msg, status: .navigating, now: now)
        return msg
    }

    private func buildMessage(
        from progress: NavProgress,
        miniMap: MiniMapSnapshot?,
        vibrateLevel: Int,
        isUrgent: Bool,
        now: Date
    ) -> WatchAlertMessage {
        let symbol = progress.displayManeuver.watchSymbol
        let distText = NavFormatters.distance(progress.distanceToNextTurnMeters)
        let etaText = NavFormatters.etaString(progress.eta)
        let totalText = NavFormatters.distance(progress.totalRemainingMeters)
        let road = NavFormatters.truncate(progress.displayStreet, maxLength: 32)

        let title: String
        let body: String
        if progress.status == .arrived {
            title = formatText("★ Đã đến nơi")
            body = formatText(road)
        } else {
            title = formatText("\(symbol) \(distText) • \(progress.displayTitle)")
            body = formatText("\(road) • Còn \(totalText) (\(etaText))")
        }

        let flatPts = miniMap.map { MiniMapProjector.flattenPoints($0.points) }
        let turnArr = miniMap?.nextTurnPoint.map { [$0.x, $0.y] }

        let packet = NavPacket(
            t: "nav",
            st: progress.status.rawValue,
            ic: progress.displayManeuver.rawValue,
            d: Int(progress.distanceToNextTurnMeters.rounded()),
            rd: formatText(road),
            td: Int(progress.totalRemainingMeters.rounded()),
            eta: etaText,
            spd: Int(progress.speedKmh.rounded()),
            vib: vibrateLevel,
            pts: flatPts,
            tn: turnArr
        )

        return WatchAlertMessage(
            title: title,
            subtitle: "",
            body: body,
            packet: packet,
            isUrgent: isUrgent,
            timestamp: now
        )
    }

    private func dispatch(_ message: WatchAlertMessage, status: NavStatus, now: Date) {
        lastSentStatus = status
        lastSentDate = now
        sentCount += 1
        lastMessage = message
        transport.send(message)
        onMessageSent?(message)
    }

    private func formatText(_ text: String) -> String {
        configuration.stripDiacritics ? NavFormatters.stripDiacritics(text) : text
    }
}
