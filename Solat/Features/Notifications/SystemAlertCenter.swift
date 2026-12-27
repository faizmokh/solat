import AppKit
import Observation
import os
import SolatCore
import UserNotifications

/// Delivers prayer alerts through macOS notifications, and reports clicks on them.
@Observable
final class SystemAlertCenter: NSObject, PrayerAlertCenter {
    /// Goes up each time the user clicks a notification, to ask for the timetable window.
    private(set) var openRequests = 0

    @ObservationIgnored private let center = UNUserNotificationCenter.current()
    @ObservationIgnored private let logger = Logger(subsystem: "com.faizmokh.Solat", category: "Notifications")
    nonisolated static let expiryKey = "expiry"

    override init() {
        super.init()
        // Set before the app finishes launching, so a click that launches it is still delivered.
        center.delegate = self
    }

    func authorization() async -> AlertAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .authorized
        }
    }

    func requestAuthorization() async -> AlertAuthorization {
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            logger.error("Notification permission request failed: \(error.localizedDescription, privacy: .public)")
            // macOS can refuse without ever asking, as it does for a copy run from a temporary folder. The status
            // then stays undetermined, which would leave the user without an explanation.
            return .denied
        }
        return await authorization()
    }

    func removeAllPending() {
        center.removeAllPendingNotificationRequests()
    }

    func replacePending(with alerts: [PrayerAlert], location: PrayerLocation, sound: AlertSound) async {
        // The system refuses alerts without permission. The scheduler plans again once it is given.
        guard await authorization() == .authorized else { return }
        await removeExpiredDelivered()

        let wanted = Set(alerts.map(\.id))
        let stale = await center.pendingNotificationRequests().filter { request in
            guard !wanted.contains(request.identifier) else { return false }
            // An alert due this very moment may not have been delivered yet, so leave it to the system.
            let next = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
            return next.map { $0 > .now } ?? false
        }
        guard !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers: stale.map(\.identifier))

        for alert in alerts {
            guard !Task.isCancelled else { return }
            do {
                try await center.add(Self.request(for: alert, location: location, sound: sound))
            } catch {
                logger.error("Couldn’t schedule \(alert.id): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Alerts missed while the Mac slept can arrive long after their prayer.
    private func removeExpiredDelivered() async {
        let expired = await center.deliveredNotifications().map(\.request).filter(Self.isExpired)
        center.removeDeliveredNotifications(withIdentifiers: expired.map(\.identifier))
    }

    nonisolated static func isExpired(_ request: UNNotificationRequest) -> Bool {
        guard let expiry = request.content.userInfo[expiryKey] as? Double else { return false }
        return Date(timeIntervalSince1970: expiry) <= .now
    }

    private static func request(
        for alert: PrayerAlert,
        location: PrayerLocation,
        sound: AlertSound
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body(at: location)
        content.userInfo = [expiryKey: alert.expiry.timeIntervalSince1970]
        content.sound = switch sound {
        case .none: nil
        case .system, .adhan: .default
        }

        // The components carry the schedule's time zone, so the Mac's own zone doesn't move the alert.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = alert.schedule.timeZone
        let components = calendar.dateComponents(
            [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: alert.fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: alert.id, content: content, trigger: trigger)
    }
}

extension SystemAlertCenter: UNUserNotificationCenterDelegate {
    /// Shows alerts while Solat is in front too, unless they come too late to be useful.
    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        Self.isExpired(notification.request) ? [] : [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        await MainActor.run { openRequests += 1 }
    }
}

private extension PrayerAlert {
    var title: String {
        let name = String(localized: prayer.title)
        return switch kind {
        case .start: name
        case let .reminder(minutes): String(localized: "\(name) in \(minutes) minutes")
        }
    }

    /// The prayer's time and place, such as "4:32 PM · Kuala Lumpur".
    func body(at location: PrayerLocation) -> String {
        let format = UserDefaults.standard.string(forKey: DefaultsKey.timeFormat).flatMap(TimeFormat.init) ?? .system
        let style = Date.FormatStyle.prayerTime(in: schedule.timeZone).locale(format.locale(basedOn: .current))
        return "\(prayerTime.formatted(style)) · \(schedule.shortPlaceName(for: location))"
    }
}
