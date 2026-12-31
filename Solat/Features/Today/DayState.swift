import SolatCore
import SwiftUI

/// One civil day's schedule seen at an instant. Only today has prayers that are past or in progress.
struct DayState {
    enum Status {
        case past, current, upcoming
    }

    let schedule: PrayerSchedule
    /// Today's snapshot, or nil when showing another day.
    let snapshot: PrayerSnapshot?
    let now: Date

    var timeZone: TimeZone {
        schedule.timeZone
    }

    func status(of prayer: Prayer) -> Status {
        guard let snapshot else { return .upcoming }
        if snapshot.currentSlot(at: now) == TimeSlot(prayer) {
            return .current
        }
        return schedule.time(for: prayer) <= now ? .past : .upcoming
    }

    /// Sunrise is past once the time has come; it is never in progress.
    func status(of slot: TimeSlot) -> Status {
        if let prayer = slot.prayer {
            return status(of: prayer)
        }
        guard snapshot != nil else { return .upcoming }
        return schedule.sunrise <= now ? .past : .upcoming
    }

    /// Whether the slot is the prayer the countdown is counting to. After Isha that is the next day's Fajr.
    func isNext(_ slot: TimeSlot, upcoming: UpcomingPrayer?) -> Bool {
        guard let upcoming, let prayer = slot.prayer, prayer == upcoming.prayer else { return false }
        return schedule.time(for: prayer) == upcoming.time
    }

    func time(of slot: TimeSlot) -> Date {
        slot.prayer.map(schedule.time(for:)) ?? schedule.sunrise
    }

    /// The next prayer and the time left until it, to the minute, such as "2h 36m".
    var nextPrayer: (prayer: Prayer, remaining: String)? {
        guard let next = snapshot?.next else { return nil }
        return (next.prayer, next.remainingText(at: now))
    }

    /// The next prayer and the time left until it in one line, such as "Maghrib in 2h 36m".
    var nextPrayerText: Text? {
        nextPrayer.map { Text("\(Text($0.prayer.title)) in \($0.remaining)") }
    }
}

extension UpcomingPrayer {
    func remainingText(at now: Date) -> String {
        Duration.seconds(minutesRemaining(at: now) * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }
}

extension DayState.Status {
    func accessibilityText(isNext: Bool = false) -> Text {
        if self == .current {
            return Text("Current prayer")
        }
        if isNext {
            return Text("Next prayer")
        }
        return Text(verbatim: "")
    }
}

// MARK: - Time text

/// A prayer time in the schedule's time zone.
struct PrayerTimeText: View {
    let time: Date
    let timeZone: TimeZone

    var body: some View {
        Text(time, format: .prayerTime(in: timeZone))
            .monospacedDigit()
    }
}

/// A prayer time with its AM or PM as a small suffix, such as "4:41" followed by "PM". On the 24-hour clock there is
/// no suffix. The digits take the font around them.
struct SuffixedTimeText: View {
    let time: Date
    let timeZone: TimeZone
    var suffixOpacity = 1.0
    @Environment(\.locale) private var locale

    var body: some View {
        let parts = PrayerTimeParts(time, in: timeZone, locale: locale)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            if parts.isDayPeriodFirst {
                dayPeriod(parts)
            }
            Text(verbatim: parts.digits)
                .monospacedDigit()
            if !parts.isDayPeriodFirst {
                dayPeriod(parts)
            }
        }
        .lineLimit(1)
        .fixedSize()
    }

    @ViewBuilder
    private func dayPeriod(_ parts: PrayerTimeParts) -> some View {
        if let dayPeriod = parts.dayPeriod {
            Text(verbatim: dayPeriod)
                .font(.caption2.weight(.medium))
                .opacity(suffixOpacity)
        }
    }
}

// MARK: - Loading

/// Shows today's schedule from the model, or loads another day's on demand.
struct DayScheduleView<Content: View>: View {
    @Environment(PrayerTimesModel.self) private var model
    let offset: Int
    var isCompact = false
    @ViewBuilder let content: (DayState) -> Content

    @State private var loaded: (key: LoadKey, result: Result<PrayerSchedule, any Error>)?
    @State private var attempt = 0

    var body: some View {
        let key = LoadKey(offset: offset, today: model.snapshot?.schedule, attempt: attempt)
        Group {
            if let snapshot = model.snapshot {
                if offset == 0 {
                    // Re-evaluate once a minute so the current prayer advances; the countdown ticks on its own.
                    TimelineView(.everyMinute) { context in
                        content(DayState(schedule: snapshot.schedule, snapshot: snapshot, now: context.date))
                    }
                } else if let loaded, loaded.key == key {
                    switch loaded.result {
                    case let .success(schedule):
                        content(DayState(schedule: schedule, snapshot: nil, now: .now))
                    case let .failure(error):
                        failure(error) { attempt += 1 }
                    }
                } else {
                    loading
                }
            } else if let error = model.lastError {
                failure(error) { Task { await model.reload() } }
            } else {
                loading
            }
        }
        // Reload when the day changes, when today's schedule does (a new day or new preferences), or on retry.
        .task(id: key) {
            guard offset != 0, model.snapshot != nil else { return }
            let result: Result<PrayerSchedule, any Error>
            do {
                result = try await .success(model.schedule(daysFromToday: offset))
            } catch is CancellationError {
                return
            } catch {
                result = .failure(error)
            }
            guard !Task.isCancelled else { return }
            loaded = (key, result)
        }
    }

    private struct LoadKey: Equatable {
        let offset: Int
        let today: PrayerSchedule?
        let attempt: Int
    }

    private var loading: some View {
        ProgressView()
            .controlSize(isCompact ? .small : .regular)
            .frame(maxWidth: .infinity, maxHeight: isCompact ? nil : .infinity)
            .padding(.vertical, isCompact ? 24 : 0)
    }

    @ViewBuilder
    private func failure(_ error: any Error, retry: @escaping () -> Void) -> some View {
        if isCompact {
            VStack {
                Label {
                    Text(ErrorMessage.text(for: error))
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.yellow)
                }
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                Button("Try Again", action: retry).buttonStyle(.bordered)
            }.padding(.vertical, 8)
        } else {
            ScheduleUnavailableView(error: error, retry: retry)
        }
    }
}

/// Says why the times couldn't be loaded, with a way to retry or change the settings.
struct ScheduleUnavailableView: View {
    let error: any Error
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Prayer Times Unavailable", systemImage: "exclamationmark.triangle")
        } description: {
            Text(ErrorMessage.text(for: error))
        } actions: {
            Button("Try Again", action: retry)
            SettingsLink {
                Text("Open Settings…")
            }
        }
    }
}
