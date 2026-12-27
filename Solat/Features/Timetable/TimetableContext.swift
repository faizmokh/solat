import SolatCore
import SwiftUI

/// A loaded week or month seen at an instant, with today's snapshot so today's prayers show their progress.
struct TimetableContext {
    let period: PeriodSchedules
    let snapshot: PrayerSnapshot
    let now: Date
    /// The day a week starts on, as `Calendar.firstWeekday` numbers it.
    let firstWeekday: Int

    var timeZone: TimeZone {
        snapshot.schedule.timeZone
    }

    var today: LocalDate {
        snapshot.schedule.date
    }

    var dates: [LocalDate] {
        period.dates
    }

    /// The day's schedule, or nil when its month hasn't been published yet.
    func day(on date: LocalDate) -> DayState? {
        if date == today {
            return DayState(schedule: snapshot.schedule, snapshot: snapshot, now: now)
        }
        return period.schedule(on: date).map { DayState(schedule: $0, snapshot: nil, now: now) }
    }

    func isPast(_ date: LocalDate) -> Bool {
        date.isBefore(today)
    }

    /// The weekday as `Calendar` numbers it, where 1 is Sunday.
    func weekday(of date: LocalDate) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.weekday, from: date.midday(in: timeZone))
    }

    func startsWeek(_ date: LocalDate) -> Bool {
        weekday(of: date) == firstWeekday
    }

    func midday(_ date: LocalDate) -> Date {
        date.midday(in: timeZone)
    }

    /// The Hijri months the period covers, such as "Jamadilakhir – Rejab 1448", when the timetable gives them.
    var hijriMonths: String? {
        guard let first = period.schedules.first?.hijri, let last = period.schedules.last?.hijri else { return nil }
        if first.year != last.year {
            return "\(first.month) \(first.year) – \(last.month) \(last.year)"
        }
        if first.month == last.month {
            return "\(first.month) \(first.year)"
        }
        return "\(first.month) – \(last.month) \(last.year)"
    }
}

/// Loads the week or month at `offset` and keeps today's prayers current while it is shown.
struct PeriodScheduleView<Content: View>: View {
    @Environment(PrayerTimesModel.self) private var model
    @Environment(\.calendar) private var calendar
    let period: SchedulePeriod
    let offset: Int
    @ViewBuilder let content: (TimetableContext) -> Content

    @State private var loaded: (key: LoadKey, result: Result<PeriodSchedules, any Error>)?
    @State private var attempt = 0

    var body: some View {
        Group {
            if let snapshot = model.snapshot {
                let isStale = loaded?.key != key
                switch loaded?.result {
                case let .success(schedules):
                    // Re-evaluate once a minute so the prayer in progress advances.
                    TimelineView(.everyMinute) { timeline in
                        content(TimetableContext(
                            period: schedules, snapshot: snapshot, now: timeline.date,
                            firstWeekday: calendar.firstWeekday
                        ))
                    }
                    // The previous period stays, dimmed, while the next loads, so the window doesn't flash.
                    .opacity(isStale ? 0.4 : 1)
                    .allowsHitTesting(!isStale)
                case let .failure(error) where !isStale:
                    ScheduleUnavailableView(error: error) { attempt += 1 }
                        .frame(minHeight: 260)
                default:
                    loading
                }
            } else if let error = model.lastError {
                ScheduleUnavailableView(error: error) { Task { await model.reload() } }
                    .frame(minHeight: 260)
            } else {
                loading
            }
        }
        // Reload when the period changes, when today's schedule does (a new day or new preferences), or on retry.
        .task(id: key) {
            guard model.snapshot != nil else { return }
            let key = key
            let result: Result<PeriodSchedules, any Error>
            do {
                result = try await .success(model.schedules(
                    for: period, offset: offset, firstWeekday: calendar.firstWeekday
                ))
            } catch is CancellationError {
                return
            } catch {
                result = .failure(error)
            }
            loaded = (key, result)
        }
    }

    private var key: LoadKey {
        LoadKey(
            period: period, offset: offset, firstWeekday: calendar.firstWeekday,
            today: model.snapshot?.schedule, attempt: attempt
        )
    }

    private struct LoadKey: Equatable {
        let period: SchedulePeriod
        let offset: Int
        let firstWeekday: Int
        let today: PrayerSchedule?
        let attempt: Int
    }

    private var loading: some View {
        ProgressView()
            .frame(maxWidth: .infinity, minHeight: 260)
    }
}

extension FocusedValues {
    /// The focused window's week or month, as periods from the current one, so the View menu can step through it.
    @Entry var periodOffset: Binding<Int>?
    /// Whether the focused window shows a week or a month.
    @Entry var schedulePeriod: Binding<SchedulePeriod>?
}
