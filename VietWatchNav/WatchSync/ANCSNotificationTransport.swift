import Foundation
import UserNotifications

/// Phase 1 transport: pushes crisp local notifications via iOS `UNUserNotificationCenter`.
/// Huawei Health automatically mirrors enabled app notifications to Huawei Watch GT 4 over ANCS with vibration.
final class ANCSNotificationTransport: NSObject, WatchTransport, UNUserNotificationCenterDelegate {
    let displayName = "Thông báo ANCS (Huawei Health)"
    private let center = UNUserNotificationCenter.current()
    private let activeNotificationId = "vietwatchnav.active_turn"
    private let testNotificationId = "vietwatchnav.test_turn"

    override init() {
        super.init()
        center.delegate = self
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func checkAuthorizationStatus() async -> Bool {
        let settings = await center.notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    func send(_ message: WatchAlertMessage) {
        let content = UNMutableNotificationContent()
        content.title = message.title
        if !message.subtitle.isEmpty {
            content.subtitle = message.subtitle
        }
        content.body = message.body
        content.sound = message.isUrgent ? .default : nil
        content.interruptionLevel = .active

        // Remove previous turn notification first so ANCS triggers a fresh vibration on the watch
        // without stacking dozens of stale notifications in iOS Notification Center.
        center.removeDeliveredNotifications(withIdentifiers: [activeNotificationId])
        center.removePendingNotificationRequests(withIdentifiers: [activeNotificationId])

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: activeNotificationId, content: content, trigger: trigger)
        center.add(request) { error in
            if let error {
                print("[ANCSNotificationTransport] Failed to schedule: \(error.localizedDescription)")
            }
        }
    }

    func sendStop() {
        center.removeDeliveredNotifications(withIdentifiers: [activeNotificationId])
        center.removePendingNotificationRequests(withIdentifiers: [activeNotificationId])
    }

    /// Fires a sample navigation alert after a short delay so the user can lock their iPhone and verify GT 4 vibration.
    func sendTestNotification(delaySeconds: TimeInterval = 3.0) {
        let content = UNMutableNotificationContent()
        content.title = "→ 150 m • Rẽ phải"
        content.body = "Lê Thánh Tôn • Còn 1.2 km (ETA 18:25)"
        content.sound = .default
        content.interruptionLevel = .active

        center.removePendingNotificationRequests(withIdentifiers: [testNotificationId])
        center.removeDeliveredNotifications(withIdentifiers: [testNotificationId])

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.5, delaySeconds), repeats: false)
        let request = UNNotificationRequest(identifier: testNotificationId, content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }

    // Show notification even while app is in foreground (helps during testing; when riding, lock iPhone for best ANCS sync).
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
