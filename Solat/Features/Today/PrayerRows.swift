import SolatCore
import SwiftUI

/// The day's five prayers as rows, each with its time, and sunrise as a smaller row under Fajr. The prayer in
/// progress is marked "now", and the next prayer is the only tinted row.
struct PrayerRows: View {
    let day: DayState

    var body: some View {
        VStack(spacing: 0) {
            ForEach(TimeSlot.allCases) { slot in
                PrayerRow(day: day, slot: slot)
            }
        }
    }
}

private struct PrayerRow: View {
    let day: DayState
    let slot: TimeSlot

    var body: some View {
        let status = day.status(of: slot)
        let time = day.time(of: slot)
        let isCurrent = status == .current
        let isNext = !isCurrent && day.isNext(slot, upcoming: day.snapshot?.next)
        let isPrayer = slot.prayer != nil
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(slot.title)
            if isCurrent {
                Text("now")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            PrayerTimeText(time: time, timeZone: day.timeZone)
        }
        .font(isPrayer ? .body.weight(isCurrent || isNext ? .semibold : .regular) : .callout)
        .foregroundStyle(foreground(status, isNext: isNext, isPrayer: isPrayer))
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: isPrayer ? 28 : 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Text(slot.title)), \(Text(time, format: .prayerTime(in: day.timeZone)))"))
        .accessibilityValue(accessibilityValue(status, isNext: isNext))
    }

    private func foreground(_ status: DayState.Status, isNext: Bool, isPrayer: Bool) -> AnyShapeStyle {
        if status == .current {
            return AnyShapeStyle(.primary)
        }
        if isNext {
            return AnyShapeStyle(.tint)
        }
        return status == .past || !isPrayer ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }

    /// "Next prayer, in 1h 46m", so the time left is read out with the row that shows it.
    private func accessibilityValue(_ status: DayState.Status, isNext: Bool) -> Text {
        if isNext, let next = day.nextPrayer {
            return Text("Next prayer, in \(next.remaining)")
        }
        return status.accessibilityText()
    }
}
