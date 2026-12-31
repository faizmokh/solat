import Foundation

/// The command-line tool's JSON. Other people's scripts read it, so only add fields; raise ``currentVersion`` when
/// one changes meaning or goes away. Fields without a value are left out. It never contains coordinates.
public struct PrayerReport: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public struct Place: Codable, Equatable, Sendable {
        public let name: String
        /// The Malaysian zone of a published timetable.
        public let zone: String?
        public let timeZone: String
    }

    public struct Time: Codable, Equatable, Sendable {
        /// A fixed identifier, such as `dhuhr`. `sunrise` is listed too, though it isn't a prayer.
        public let id: String
        public let name: String
        /// ISO 8601 with the place's UTC offset.
        public let time: String
        public let displayTime: String
    }

    public struct Next: Codable, Equatable, Sendable {
        public let id: String
        public let name: String
        public let time: String
        public let displayTime: String
        public let minutesRemaining: Int
    }

    public struct Day: Codable, Equatable, Sendable {
        public let date: String
        public let hijriDate: String?
        public let times: [Time]
    }

    public let version: Int
    public let location: Place
    public let method: String
    public var next: Next?
    /// The prayer whose time is in progress.
    public var current: String?
    public var today: Day?
    public var days: [Day]?

    public func json() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try String(bytes: encoder.encode(self), encoding: .utf8) ?? ""
    }
}

/// Looks up schedules and describes them for the command-line tool.
public struct PrayerReporter {
    private let service: PrayerScheduleService
    private let settings: SharedSettings
    private let locale: Locale
    private let slotName: (TimeSlot) -> String
    private let placeName: (PrayerSchedule) -> String

    /// - Parameters:
    ///   - slotName: The localized name of a prayer or sunrise.
    ///   - placeName: The name to show for the saved location, given one of its schedules.
    public init(
        service: PrayerScheduleService = PrayerScheduleService(),
        settings: SharedSettings,
        locale: Locale = .current,
        slotName: @escaping (TimeSlot) -> String,
        placeName: @escaping (PrayerSchedule) -> String
    ) {
        self.service = service
        self.settings = settings
        self.locale = settings.timeFormat.locale(basedOn: locale)
        self.slotName = slotName
        self.placeName = placeName
    }

    public func report(_ kind: CommandLineRequest.Report, at now: Date) async throws -> PrayerReport {
        if kind == .month {
            let month = try await service.schedules(
                for: .month, offset: 0, at: now, preferences: settings.preferences, firstWeekday: 1
            )
            guard let first = month.schedules.first else { throw PrayerTimesError.timetableUnavailable }
            var report = report(for: first)
            report.days = month.schedules.map(day)
            return report
        }

        let snapshot = try await service.snapshot(at: now, preferences: settings.preferences)
        let next = time(TimeSlot(snapshot.next.prayer), at: snapshot.next.time, in: snapshot.schedule.timeZone)
        var report = report(for: snapshot.schedule)
        report.next = PrayerReport.Next(
            id: next.id, name: next.name, time: next.time, displayTime: next.displayTime,
            minutesRemaining: snapshot.next.minutesRemaining(at: now)
        )
        if kind == .today {
            let current = snapshot.overnightIsha(at: now) == nil ? snapshot.currentSlot(at: now) : .isha
            report.current = current?.rawValue
            report.today = day(snapshot.schedule)
        }
        return report
    }

    private func report(for schedule: PrayerSchedule) -> PrayerReport {
        PrayerReport(
            version: PrayerReport.currentVersion,
            location: PrayerReport.Place(
                name: placeName(schedule),
                zone: schedule.source.zone?.code,
                timeZone: schedule.timeZone.identifier
            ),
            method: settings.preferences.method.rawValue
        )
    }

    private func day(_ schedule: PrayerSchedule) -> PrayerReport.Day {
        let date = schedule.date.midday(in: schedule.timeZone)
        return PrayerReport.Day(
            date: date.formatted(Date.ISO8601FormatStyle(timeZone: schedule.timeZone).year().month().day()),
            hijriDate: schedule.hijriDate,
            times: TimeSlot.allCases.map { slot in
                time(slot, at: slot.prayer.map(schedule.time(for:)) ?? schedule.sunrise, in: schedule.timeZone)
            }
        )
    }

    private func time(_ slot: TimeSlot, at time: Date, in timeZone: TimeZone) -> PrayerReport.Time {
        var display = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        display.timeZone = timeZone
        return PrayerReport.Time(
            id: slot.rawValue,
            name: slotName(slot),
            time: time.formatted(Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: timeZone)),
            displayTime: time.formatted(display)
        )
    }
}

public extension PrayerReport {
    /// The report as aligned text for reading in a terminal.
    func text() -> String {
        if let days {
            return Self.table(for: days, title: title)
        }
        guard let next else { return title }
        guard let today else {
            return "\(next.name) \(next.displayTime) (\(Self.countdown(next.minutesRemaining)))"
        }
        let width = today.times.map(\.name.count).max() ?? 0
        let rows = today.times.map { "\(Self.pad($0.name, to: width))  \($0.displayTime)" }
        let footer = "\(next.name) \(next.displayTime) (\(Self.countdown(next.minutesRemaining)))"
        return (["\(title), \(today.date)", ""] + rows + ["", "→ \(footer)"]).joined(separator: "\n")
    }

    private var title: String {
        guard let zone = location.zone, zone != location.name else { return location.name }
        return "\(location.name) · \(zone)"
    }

    private static func table(for days: [Day], title: String) -> String {
        let header = [""] + (days.first?.times.map(\.name) ?? [])
        let rows = [header] + days.map { [$0.date] + $0.times.map(\.displayTime) }
        let widths = header.indices.map { column in rows.map { $0[column].count }.max() ?? 0 }
        let lines = rows.map { row in
            zip(row, widths).map { pad($0, to: $1) }.joined(separator: "  ").trimmingSuffix { $0 == " " }
        }
        return ([title, ""] + lines).joined(separator: "\n")
    }

    private static func countdown(_ minutes: Int) -> String {
        let (hours, rest) = minutes.quotientAndRemainder(dividingBy: 60)
        return hours == 0 ? "\(rest)m" : "\(hours)h \(rest)m"
    }

    private static func pad(_ text: String, to width: Int) -> String {
        text + String(repeating: " ", count: max(0, width - text.count))
    }
}

private extension String {
    func trimmingSuffix(while predicate: (Character) -> Bool) -> String {
        var text = self
        while let last = text.last, predicate(last) {
            text.removeLast()
        }
        return text
    }
}
