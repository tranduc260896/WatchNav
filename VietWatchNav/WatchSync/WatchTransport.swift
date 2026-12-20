import Foundation

/// Message handed to any `WatchTransport` implementation.
/// - Phase 1 (`ANCSNotificationTransport`) uses `title` & `body` to mirror via iOS notifications -> Huawei Health -> GT 4.
/// - Phase 2 (`BLEWatchTransport`) will serialize `packet` directly into a compact JSON/binary frame (< 200 bytes) for the LiteOS watch app.
struct WatchAlertMessage: Equatable, Sendable {
    let title: String
    let subtitle: String
    let body: String
    let packet: NavPacket
    let isUrgent: Bool
    let timestamp: Date
}

/// Pluggable transport abstraction (Approach 3: swap Phase 1 ANCS for Phase 2 BLE/WearEngine without touching navigation logic).
protocol WatchTransport: AnyObject {
    var displayName: String { get }
    func requestAuthorization() async -> Bool
    func send(_ message: WatchAlertMessage)
    func sendStop()
}
