import SolatCore
import SwiftUI

/// A printed timetable: a row for each day and a column for each time, so any time is found by
/// running down a column. Today's row is a raised pane, and a month scrolls with a rule between weeks. The window
/// can be made taller until the whole month shows.
struct TableLayout: View {
    let context: TimetableContext
    @AppStorage(DefaultsKey.showsHijriDate) private var showsHijriDate = false
    /// The height of all of a month's rows, which is as tall as the scrolling area usefully gets.
    @State private var monthHeight: CGFloat?

    /// The scrolling area's height when the window is at its smallest.
    private static let minimumMonthHeight: CGFloat = 432

    var body: some View {
        let isMonth = context.period.period == .month
        let showsHijri = showsHijriDate && context.period.schedules.contains { $0.hijri != nil }
        VStack(spacing: 0) {
            TableRowLayout(height: 28, showsHijri: showsHijri) {
                Color.clear
            } hijri: {
                Text("Hijri")
            } cell: { slot in
                Text(slot.title)
                    .lineLimit(1)
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityHidden(true)

            Divider()
                .padding(.horizontal, 16)

            if isMonth {
                ScrollViewReader { proxy in
                    ScrollView {
                        rows(showsHijri: showsHijri, isMonth: true)
                            .onGeometryChange(for: CGFloat.self, of: \.size.height) { monthHeight = $0 }
                    }
                    .frame(
                        minHeight: Self.minimumMonthHeight,
                        maxHeight: max(monthHeight ?? .infinity, Self.minimumMonthHeight)
                    )
                    .onAppear { proxy.scrollTo(context.today, anchor: .center) }
                }
                // A new month starts at its top, or at today.
                .id(context.dates.first)
            } else {
                rows(showsHijri: showsHijri, isMonth: false)
            }
        }
    }

    private func rows(showsHijri: Bool, isMonth: Bool) -> some View {
        VStack(spacing: 2) {
            ForEach(context.dates, id: \.self) { date in
                if isMonth, context.startsWeek(date), date != context.dates.first {
                    Divider()
                        .padding(.horizontal, 16)
                        .padding(.vertical, 3)
                }
                TableRow(context: context, date: date, height: isMonth ? 38 : 42, showsHijri: showsHijri)
                    .id(date)
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 8)
    }
}

private struct TableRow: View {
    let context: TimetableContext
    let date: LocalDate
    let height: CGFloat
    let showsHijri: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let day = context.day(on: date)
        let isToday = date == context.today
        let isPast = context.isPast(date)
        let style = Date.FormatStyle(timeZone: context.timeZone)
        TableRowLayout(height: height, showsHijri: showsHijri) {
            // The locale formats each part, so the weekday's name and the day's digits follow the device.
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(context.midday(date), format: style.weekday(.abbreviated))
                    .fontWeight(isToday ? .semibold : .regular)
                    .foregroundStyle(isPast ? .secondary : .primary)
                Text(context.midday(date), format: style.day())
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.body)
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(context.midday(date), format: .dayAndMonth(in: context.timeZone)))
            .accessibilityValue(isToday ? Text("Today") : Text(verbatim: ""))
        } hijri: {
            if let hijri = day?.schedule.hijri {
                // The month is named where it starts and at the top; elsewhere the day number is enough.
                Text(verbatim: hijri.day == 1 || date == context.dates
                    .first ? "\(hijri.day) \(hijri.month)" : "\(hijri.day)")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        } cell: { slot in
            TimetableCell(day: day, slot: slot, isPastDay: isPast, upcoming: context.snapshot.next)
        }
        .background {
            if isToday {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    // The window is white in light mode, so a white pane would not show there.
                    .fill(colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.05))
                    .padding(.horizontal, 6)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// The columns the header and every row share: the day, the Hijri date when there is one, then the six times.
private struct TableRowLayout<Day: View, Hijri: View, Cell: View>: View {
    let height: CGFloat
    let showsHijri: Bool
    @ViewBuilder let day: Day
    @ViewBuilder let hijri: Hijri
    @ViewBuilder let cell: (TimeSlot) -> Cell

    var body: some View {
        HStack(spacing: 0) {
            day
                .frame(width: 68, alignment: .leading)
            if showsHijri {
                hijri
                    .frame(width: 92, alignment: .leading)
                    .padding(.leading, 10)
            }
            ForEach(TimeSlot.allCases) { slot in
                cell(slot)
                    // The minimum keeps the columns equal when a time is wider than its share.
                    .frame(minWidth: 0, maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: height)
    }
}
