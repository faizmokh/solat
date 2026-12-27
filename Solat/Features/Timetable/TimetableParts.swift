import SolatCore
import SwiftUI

/// One time in a dense layout. The next prayer is the only tinted time; past times and sunrise recede.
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
            PrayerTimeText(time: time, timeZone: day.timeZone)
                .font(.callout.weight(status == .current || isNext ? .semibold : .regular))
                .foregroundStyle(foreground(status, isNext: isNext))
                .lineLimit(1)
                .padding(.horizontal, 6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(Text(slot.title)), \(Text(time, format: .prayerTime(in: day.timeZone)))"))
                .accessibilityValue(status.accessibilityText(isNext: isNext))
        } else {
            Text(verbatim: "–")
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 6)
                .accessibilityLabel(Text("\(Text(slot.title)), not published yet"))
        }
    }

    private func foreground(_ status: DayState.Status, isNext: Bool) -> AnyShapeStyle {
        if status == .current {
            return AnyShapeStyle(.primary)
        }
        if isNext {
            return AnyShapeStyle(.tint)
        }
        let recedes = isPastDay || status == .past || slot.prayer == nil
        return recedes ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }
}
