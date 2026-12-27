import SolatCore
import SwiftUI

/// The window shown from the menu bar: the time left until the next prayer, then today's or tomorrow's schedule.
struct MenuBarContentView: View {
    @Environment(PrayerTimesModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    @State private var offset = 0

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)

            DayScheduleView(offset: offset, isCompact: true) { day in
                PrayerRows(day: day)
            }
            .padding(.horizontal, 6)

            footer
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 12)
        }
        .frame(width: 300)
        .onDisappear { offset = 0 }
    }

    // MARK: - Parts

    private var header: some View {
        let zone = model.snapshot?.schedule.timeZone ?? model.preferences.scheduleTimeZone
        let date = Text(model.midday(daysFromToday: offset), format: .dayAndMonth(in: zone, abbreviated: true))
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                date
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button(offset == 0 ? "Tomorrow" : "Today") {
                    offset = 1 - offset
                }
                .buttonStyle(.accessoryBar)
                .controlSize(.small)
            }
            headline
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// "Asr in 3h 21m" for today, kept current to the minute. Tomorrow has no countdown of its own.
    @ViewBuilder private var headline: some View {
        if offset == 1 {
            Text("Tomorrow")
        } else if let snapshot = model.snapshot {
            TimelineView(.everyMinute) { tick in
                DayState(schedule: snapshot.schedule, snapshot: snapshot, now: tick.date).nextPrayerText
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            LocationMenu()
                .padding(.leading, -8)

            Button {
                openWindow(id: WindowID.main)
                NSApp.activate()
            } label: {
                Label("Open Timetable", systemImage: "calendar")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.accessoryBar)
            .help("Open Timetable")
            .keyboardShortcut("o")

            SettingsLink {
                Label("Settings…", systemImage: "gearshape")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.accessoryBar)
            .help("Settings… (⌘,)")
            .keyboardShortcut(",")

            Menu {
                #if !DEBUG
                    UpdateButton()
                    Divider()
                #endif
                Button("Quit Solat") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More")
        }
    }
}

#Preview {
    MenuBarContentView()
        .environment(PrayerTimesModel.preview())
        .environment(LocationUpdater())
}
