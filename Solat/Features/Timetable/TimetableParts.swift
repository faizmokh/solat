import SolatCore
import SwiftUI

/// One time in a dense layout. The next prayer is the only filled time; past times and sunrise recede, and today's
/// times are larger.
struct TimetableCell: View {
    let day: DayState?
    let slot: TimeSlot
    var isPastDay = false
    /// The prayer the countdown is counting to, so this cell can be tied to it.
    var upcoming: UpcomingPrayer?

    var body: some View {
        if let day {
            let status = day.status(of: slot)
            let time = day.time(of: slot)
            let isNext = status != .current && day.isNext(slot, upcoming: upcoming)
            let isToday = day.snapshot != nil
            let weight: Font.Weight = status == .current || isNext ? .semibold : isToday ? .medium : .regular
            SuffixedTimeText(time: time, timeZone: day.timeZone)
                .font((isToday ? Font.title3 : .body).weight(weight))
                .foregroundStyle(foreground(status, isNext: isNext))
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background {
                    if isNext {
                        Capsule().fill(.tint)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(Text(slot.title)), \(Text(time, format: .prayerTime(in: day.timeZone)))"))
                .accessibilityValue(status.accessibilityText(isNext: isNext))
        } else {
            Text(verbatim: "–")
                .foregroundStyle(.tertiary)
                .accessibilityLabel(Text("\(Text(slot.title)), not published yet"))
        }
    }

    private func foreground(_ status: DayState.Status, isNext: Bool) -> AnyShapeStyle {
        if status == .current {
            return AnyShapeStyle(.primary)
        }
        if isNext {
            return AnyShapeStyle(Color.onAccent)
        }
        let recedes = isPastDay || status == .past || slot.prayer == nil
        return recedes ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }
}
