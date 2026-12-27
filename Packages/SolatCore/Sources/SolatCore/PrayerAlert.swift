import Foundation

/// One notification to deliver: when a prayer begins, or a few minutes before.
public struct PrayerAlert: Equatable, Identifiable, Sendable {
    public enum Kind: Equatable, Sendable {
        case start
        case reminder(minutes: Int)
    }

    public let prayer: Prayer
    public let kind: Kind
    public let schedule: PrayerSchedule
    /// When the alert stops being useful: the prayer's start for a reminder, or the end of the prayer's time.
    public let expiry: Date

    public var prayerTime: Date {
        schedule.time(for: prayer)
    }

    public var fireDate: Date {
        switch kind {
        case .start: prayerTime
        case let .reminder(minutes): prayerTime.addingTimeInterval(-60 * Double(minutes))
        }
    }

    /// The same prayer always has the same identifier, so planning again replaces its alert.
    public var id: String {
        let date = schedule.date
        let suffix = kind == .start ? "start" : "reminder"
        return "\(date.year)-\(date.month)-\(date.day)-\(prayer.rawValue)-\(suffix)"
    }
}

/// Turns schedules into the alerts to hand to the system.
public enum PrayerAlertPlanner {
    /// How many days ahead to plan, so alerts keep arriving while the app is closed.
    public static let days = 7
    /// The most pending notifications Apple documents the system keeping for one app.
    public static let limit = 64

    /// The alerts still to come, soonest first.
    public static func alerts(
        for schedules: [PrayerSchedule],
        preferences: NotificationPreferences,
        after now: Date,
        limit: Int = limit
    ) -> [PrayerAlert] {
        guard preferences.isEnabled else { return [] }
        let schedules = schedules.sorted { $0.date.isBefore($1.date) }
        var alerts: [PrayerAlert] = []
        for (index, schedule) in schedules.enumerated() {
            let following = index + 1 < schedules.count ? schedules[index + 1] : nil
            for prayer in Prayer.allCases where preferences.prayers.contains(prayer) {
                let end = end(of: prayer, in: schedule, following: following)
                alerts.append(PrayerAlert(prayer: prayer, kind: .start, schedule: schedule, expiry: end))
                if let minutes = preferences.reminderMinutes {
                    alerts.append(PrayerAlert(
                        prayer: prayer, kind: .reminder(minutes: minutes), schedule: schedule,
                        expiry: schedule.time(for: prayer)
                    ))
                }
            }
        }
        return Array(alerts.filter { $0.fireDate > now }.sorted { $0.fireDate < $1.fireDate }.prefix(limit))
    }

    private static func end(of prayer: Prayer, in schedule: PrayerSchedule, following: PrayerSchedule?) -> Date {
        switch prayer {
        case .fajr: return schedule.sunrise
        case .dhuhr: return schedule.asr
        case .asr: return schedule.maghrib
        case .maghrib: return schedule.isha
        case .isha:
            // The next day may be missing when its month isn't published yet.
            let latest = schedule.fajr.addingTimeInterval(86400)
            return min(following?.fajr ?? latest, latest)
        }
    }
}
