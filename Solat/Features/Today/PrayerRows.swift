import SolatCore
import SwiftUI

/// The day's five prayers and sunrise as rows, each with its time. The prayer in progress is semibold, and the next
/// prayer is a filled pane that also says how long is left.
struct PrayerRows: View {
    let day: DayState

    var body: some View {
        VStack(spacing: 0) {
            ForEach(TimeSlot.allCases) { slot in
                if let next = day.snapshot?.next, day.status(of: slot) != .current, day.isNext(slot, upcoming: next) {
                    NextPrayerPane(day: day, next: next)
                } else {
                    PrayerRow(day: day, slot: slot)
                }
            }
            // After Isha the next prayer is tomorrow's Fajr, which has no row of its own today.
            if let next = day.snapshot?.next, next.time > day.schedule.time(for: .isha) {
                NextPrayerPane(day: day, next: next)
            }
        }
        .padding(.bottom, 4)
    }
}

private struct PrayerRow: View {
    let day: DayState
    let slot: TimeSlot

    var body: some View {
        let status = day.status(of: slot)
        let time = day.time(of: slot)
        // Another day has nothing passed or in progress, so none of its rows recede.
        let recedes = day.snapshot != nil && (status == .past || slot.prayer == nil)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(slot.title)
            Spacer(minLength: 0)
            SuffixedTimeText(time: time, timeZone: day.timeZone, suffixOpacity: recedes ? 1 : 0.7)
        }
        .font(.body.weight(status == .current ? .semibold : .regular))
        .foregroundStyle(recedes ? .secondary : .primary)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Text(slot.title)), \(Text(time, format: .prayerTime(in: day.timeZone)))"))
        .accessibilityValue(status.accessibilityText())
    }
}

/// The next prayer, the time left until it, and its time, on one line.
private struct NextPrayerPane: View {
    let day: DayState
    let next: UpcomingPrayer

    var body: some View {
        let remaining = next.remainingText(at: day.now)
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(next.prayer.title)
                .font(.title.bold())
                .tracking(Self.tracking)
            Text("in \(remaining)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
            Spacer(minLength: 0)
            SuffixedTimeText(time: next.time, timeZone: day.timeZone)
                .font(.title.weight(.semibold))
                .tracking(Self.tracking)
        }
        .lineLimit(1)
        .foregroundStyle(Color.onAccent)
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .background(.tint, in: .rect(cornerRadius: 10, style: .continuous))
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text("\(Text(next.prayer.title)), \(Text(next.time, format: .prayerTime(in: day.timeZone)))")
        )
        // The time left is read out with the row that shows it.
        .accessibilityValue(Text("Next prayer, in \(remaining)"))
    }

    /// Slightly tighter than the system's, for the two large texts.
    private static let tracking: CGFloat = -0.44
}
