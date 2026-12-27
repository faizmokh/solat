import Foundation

/// A row in the day's timetable. Sunrise is shown alongside the five prayers because it ends Fajr.
public enum TimeSlot: String, CaseIterable, Identifiable, Sendable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha

    public var id: Self {
        self
    }

    public init(_ prayer: Prayer) {
        switch prayer {
        case .fajr: self = .fajr
        case .dhuhr: self = .dhuhr
        case .asr: self = .asr
        case .maghrib: self = .maghrib
        case .isha: self = .isha
        }
    }

    public var prayer: Prayer? {
        switch self {
        case .fajr: .fajr
        case .sunrise: nil
        case .dhuhr: .dhuhr
        case .asr: .asr
        case .maghrib: .maghrib
        case .isha: .isha
        }
    }
}

/// The next obligatory prayer, which may fall on the following civil day.
public struct UpcomingPrayer: Equatable, Sendable {
    public let prayer: Prayer
    public let time: Date

    /// Round up so a future prayer never appears to be zero minutes away.
    public func minutesRemaining(at instant: Date) -> Int {
        max(0, Int(ceil(time.timeIntervalSince(instant) / 60)))
    }

    public init(prayer: Prayer, time: Date) {
        self.prayer = prayer
        self.time = time
    }
}

/// Today's schedule at the user's location, plus the next prayer even when it is tomorrow's Fajr.
public struct PrayerSnapshot: Equatable, Sendable {
    public struct Entry: Identifiable, Equatable, Sendable {
        public let slot: TimeSlot
        public let time: Date

        public var id: TimeSlot {
            slot
        }
    }

    public let schedule: PrayerSchedule
    public let next: UpcomingPrayer
    /// The previous civil day's Isha, looked up only when the snapshot is taken before today's Fajr.
    public let previousIsha: Date?

    public init(schedule: PrayerSchedule, next: UpcomingPrayer, previousIsha: Date? = nil) {
        self.schedule = schedule
        self.next = next
        self.previousIsha = previousIsha
    }

    /// Last night's Isha while its time lasts, from after midnight until today's Fajr. Today's schedule has no
    /// prayer in progress then, since Isha started on the previous civil day.
    public func overnightIsha(at instant: Date) -> Date? {
        guard let previousIsha, previousIsha <= instant, instant < schedule.fajr else { return nil }
        return previousIsha
    }

    public var entries: [Entry] {
        TimeSlot.allCases.map { slot in
            Entry(slot: slot, time: slot.prayer.map(schedule.time(for:)) ?? schedule.sunrise)
        }
    }

    /// Most recent timetable event, including sunrise. Before Fajr the night continues.
    public func latestSlot(at instant: Date) -> TimeSlot {
        entries.last { $0.time <= instant }?.slot ?? .isha
    }

    /// The prayer whose time is in progress. Fajr ends at sunrise, so nothing is current until Dhuhr.
    public func currentSlot(at instant: Date) -> TimeSlot? {
        guard let current = schedule.currentPrayer(at: instant) else { return nil }
        if current.prayer == .fajr, instant >= schedule.sunrise {
            return nil
        }
        return TimeSlot(current.prayer)
    }
}
