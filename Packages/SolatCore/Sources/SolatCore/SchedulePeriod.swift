import Foundation

/// A span of civil days the window shows at once.
public enum SchedulePeriod: String, CaseIterable, Identifiable, Sendable {
    case week, month

    public var id: Self {
        self
    }
}

/// Every civil day of a week or month at the location, with the schedules that could be looked up.
///
/// A week can straddle two months. When one of them hasn't been published yet, its days have no schedule.
public struct PeriodSchedules: Equatable, Sendable {
    public let period: SchedulePeriod
    /// Every day of the period, in ascending order.
    public let dates: [LocalDate]
    public let schedules: [PrayerSchedule]

    public init(period: SchedulePeriod, dates: [LocalDate], schedules: [PrayerSchedule]) {
        self.period = period
        self.dates = dates
        self.schedules = schedules
    }

    public func schedule(on date: LocalDate) -> PrayerSchedule? {
        schedules.first { $0.date == date }
    }
}

public extension LocalDate {
    /// Midday on this civil day, suitable for formatting the date itself in `timeZone`.
    func midday(in timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    /// Whether this civil day comes before `other`.
    func isBefore(_ other: LocalDate) -> Bool {
        (year, month, day) < (other.year, other.month, other.day)
    }
}

public extension PrayerScheduleService {
    /// The schedules for the week or month `offset` periods from the current one at the location.
    ///
    /// - Parameter firstWeekday: The day a week starts on, as `Calendar.firstWeekday` numbers it (1 is Sunday).
    func schedules(
        for period: SchedulePeriod,
        offset: Int,
        at now: Date,
        preferences: PrayerPreferences,
        firstWeekday: Int
    ) async throws -> PeriodSchedules {
        let dates = try Self.dates(
            in: period, offset: offset, from: now, in: preferences.scheduleTimeZone, firstWeekday: firstWeekday
        )
        let schedules = try await schedules(on: dates, preferences: preferences)
        return PeriodSchedules(period: period, dates: dates, schedules: schedules)
    }

    /// The schedules for today and the days after it at the location, leaving out days that aren't published yet.
    func schedules(
        forDays count: Int,
        from now: Date,
        preferences: PrayerPreferences
    ) async throws -> [PrayerSchedule] {
        let timeZone = preferences.scheduleTimeZone
        let dates = try (0 ..< count).map { offset in
            try LocalDate(Self.midday(daysAfter: offset, from: now, in: timeZone), in: timeZone)
        }
        return try await schedules(on: dates, preferences: preferences)
    }

    private func schedules(on dates: [LocalDate], preferences: PrayerPreferences) async throws -> [PrayerSchedule] {
        var months: [LocalMonth] = []
        for date in dates where !months.contains(date.civilMonth) {
            months.append(date.civilMonth)
        }

        // Keep the days of a month that loads even when a neighbouring month isn't available yet.
        let wanted = Set(dates)
        var schedules: [PrayerSchedule] = []
        var firstError: (any Error)?
        for month in months {
            do {
                schedules += try await provider.schedules(in: month, preferences: preferences, refresh: false)
                    .filter { wanted.contains($0.date) }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                firstError = firstError ?? error
            }
        }
        if schedules.isEmpty, let firstError {
            throw firstError
        }
        return schedules
    }

    /// Every civil day of the week or month `offset` periods from the one containing `now`.
    static func dates(
        in period: SchedulePeriod,
        offset: Int,
        from now: Date,
        in timeZone: TimeZone,
        firstWeekday: Int
    ) throws -> [LocalDate] {
        let calendar = calendar(in: timeZone, firstWeekday: firstWeekday)
        let component = period.component
        guard let anchor = calendar.date(byAdding: component, value: offset, to: calendar.startOfDay(for: now)),
              let interval = calendar.dateInterval(of: component, for: anchor),
              let count = calendar.dateComponents([.day], from: interval.start, to: interval.end).day
        else {
            throw PrayerTimesError.invalidDate
        }
        return try (0 ..< count).map { index in
            try LocalDate(midday(daysAfter: index, from: interval.start, in: timeZone), in: timeZone)
        }
    }

    /// How many periods from the current one the period containing `date` is.
    static func offset(
        of date: LocalDate,
        for period: SchedulePeriod,
        from now: Date,
        in timeZone: TimeZone,
        firstWeekday: Int
    ) -> Int {
        let calendar = calendar(in: timeZone, firstWeekday: firstWeekday)
        guard let current = calendar.dateInterval(of: period.component, for: now)?.start,
              let target = calendar.dateInterval(of: period.component, for: date.midday(in: timeZone))?.start
        else { return 0 }
        switch period {
        case .week:
            // Count from midday so a daylight-saving change in between can't round a week away.
            let days = calendar.dateComponents(
                [.day],
                from: midday(daysAfter: 0, from: current, in: timeZone),
                to: midday(daysAfter: 0, from: target, in: timeZone)
            ).day ?? 0
            return days / 7
        case .month:
            return calendar.dateComponents([.month], from: current, to: target).month ?? 0
        }
    }

    private static func calendar(in timeZone: TimeZone, firstWeekday: Int) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = (1 ... 7).contains(firstWeekday) ? firstWeekday : 1
        return calendar
    }
}

private extension SchedulePeriod {
    var component: Calendar.Component {
        switch self {
        case .week: .weekOfYear
        case .month: .month
        }
    }
}
