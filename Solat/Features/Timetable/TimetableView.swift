import SolatCore
import SwiftUI

/// The main window: a week or a month of prayer times, with today marked. The window's title is the period
/// shown. The place is at the bottom, where it can be changed, beside the time left until the next prayer.
struct TimetableView: View {
    @Environment(PrayerTimesModel.self) private var model
    @Environment(\.calendar) private var calendar
    @AppStorage("timetablePeriod") private var period = SchedulePeriod.week
    @State private var offset = 0
    @State private var hijriMonths: String?

    var body: some View {
        VStack(spacing: 0) {
            PeriodScheduleView(period: period, offset: offset) { context in
                TableLayout(context: context)
                    .onChange(of: context.hijriMonths, initial: true) { hijriMonths = $1 }
            }
            // Outside the schedule, so the place can still be changed when its times can't be loaded.
            TimetableFooter(hijriMonths: model.snapshot == nil ? nil : hijriMonths)
        }
        // The window hugs a week. A month scrolls, and the window can grow until all of it shows.
        .frame(minWidth: 660, idealWidth: 700, maxWidth: 920)
        .navigationTitle(title)
        .toolbar { toolbar }
        .focusedSceneValue(\.periodOffset, $offset)
        .focusedSceneValue(\.schedulePeriod, periodBinding)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Picker("View", selection: periodBinding) {
                Text("Week").tag(SchedulePeriod.week)
                Text("Month").tag(SchedulePeriod.month)
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .help("Show a Week or a Month")
        }

        // Keeps the menu and the buttons in separate groups where toolbar items share a background.
        if #available(macOS 26, *) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
        }

        ToolbarItem(placement: .primaryAction) {
            ControlGroup {
                Button {
                    offset -= 1
                } label: {
                    Label(period == .month ? "Previous Month" : "Previous Week", systemImage: "chevron.left")
                }
                .help(period == .month ? "Previous Month" : "Previous Week")

                Button(period == .month ? "This Month" : "This Week") {
                    offset = 0
                }
                .disabled(offset == 0)
                .help(period == .month ? "Go to This Month" : "Go to This Week")

                Button {
                    offset += 1
                } label: {
                    Label(period == .month ? "Next Month" : "Next Week", systemImage: "chevron.right")
                }
                .help(period == .month ? "Next Month" : "Next Week")
            }
        }
    }

    // MARK: - State

    /// Switching between week and month keeps today, or the start of the shown period, in view.
    private var periodBinding: Binding<SchedulePeriod> {
        Binding {
            period
        } set: { newValue in
            guard newValue != period else { return }
            if let anchor = anchorDate {
                offset = model.offset(of: anchor, for: newValue, firstWeekday: calendar.firstWeekday)
            }
            period = newValue
        }
    }

    private var timeZone: TimeZone {
        model.snapshot?.schedule.timeZone ?? model.preferences.scheduleTimeZone
    }

    /// Reading the snapshot ties the dates to the model, so they move on when the day changes.
    private var dates: [LocalDate] {
        _ = model.snapshot
        return model.dates(in: period, offset: offset, firstWeekday: calendar.firstWeekday)
    }

    /// Today when the shown period has it, otherwise the period's first day.
    private var anchorDate: LocalDate? {
        let dates = dates
        let today = try? LocalDate(model.midday(daysFromToday: 0), in: timeZone)
        if let today, dates.contains(today) {
            return today
        }
        return dates.first
    }

    /// "December 2026" for a month, or "7 – 13 Dec 2026" for a week, in the device's order.
    private var title: Text {
        let dates = dates
        guard let first = dates.first?.midday(in: timeZone), let last = dates.last?.midday(in: timeZone) else {
            return Text("Solat")
        }
        switch period {
        case .month:
            return Text(first, format: Date.FormatStyle(timeZone: timeZone).month(.wide).year())
        case .week:
            return Text(
                first ..< last,
                format: Date.IntervalFormatStyle(timeZone: timeZone).day().month(.abbreviated).year()
            )
        }
    }
}

/// The place the times are for, the Hijri months the period covers when Settings asks for them, then the countdown.
private struct TimetableFooter: View {
    @Environment(PrayerTimesModel.self) private var model
    @AppStorage(DefaultsKey.showsHijriDate) private var showsHijriDate = false
    let hijriMonths: String?

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                LocationMenu(showsZone: true)
                    // The button's own inset would put its icon right of the column above.
                    .padding(.leading, -12)
                if showsHijriDate, let hijriMonths {
                    Text(hijriMonths)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                countdown
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    /// "Asr in 3h 21m", kept current to the minute.
    @ViewBuilder private var countdown: some View {
        if let snapshot = model.snapshot {
            TimelineView(.everyMinute) { tick in
                DayState(schedule: snapshot.schedule, snapshot: snapshot, now: tick.date).nextPrayerText
            }
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .fixedSize()
        }
    }
}

#Preview {
    TimetableView()
        .environment(PrayerTimesModel.preview())
        .environment(LocationUpdater())
}
