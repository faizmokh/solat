import SolatCore
import SwiftUI

/// The window shown from the menu bar: today's schedule, where the next prayer says how long is left, or tomorrow's.
struct MenuBarContentView: View {
    @Environment(PrayerTimesModel.self) private var model
    @Environment(\.openWindow) private var openWindow

    @State private var offset = 0

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)

            DayScheduleView(offset: offset, isCompact: true) { day in
                PrayerRows(day: day)
            }
            .padding(.horizontal, 6)

            footer
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 14)
        }
        .frame(width: 300)
        .onDisappear { offset = 0 }
    }

    // MARK: - Parts

    private var header: some View {
        let zone = model.snapshot?.schedule.timeZone ?? model.preferences.scheduleTimeZone
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(model.midday(daysFromToday: offset), format: .dayAndMonth(in: zone, abbreviated: true))
                .monospacedDigit()
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            dayButton
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    /// "Tomorrow ›", or "‹ Today" to come back.
    private var dayButton: some View {
        Button {
            offset = 1 - offset
        } label: {
            HStack(spacing: 3) {
                if offset == 0 {
                    Text("Tomorrow")
                    Text(verbatim: "›")
                } else {
                    Text(verbatim: "‹")
                    Text("Today")
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(offset == 0 ? Text("Tomorrow") : Text("Today"))
    }

    private var footer: some View {
        HStack(spacing: 4) {
            LocationMenu()

            Button {
                openWindow(id: WindowID.main)
                NSApp.activate()
            } label: {
                Text("Timetable")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Open Timetable")
            .keyboardShortcut("o")

            Menu {
                SettingsLink {
                    Text("Settings…")
                }
                .keyboardShortcut(",")
                Divider()
                #if !DEBUG
                    UpdateButton()
                    Divider()
                #endif
                Button("Quit Solat") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            } label: {
                Label("Settings and More", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
                    .imageScale(.large)
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Settings and More")
            .accessibilityLabel(Text("Settings and More"))
        }
    }
}

#Preview {
    MenuBarContentView()
        .environment(PrayerTimesModel.preview())
        .environment(LocationUpdater())
}
