import Foundation

/// A line of times to scale: the day from Fajr to Isha, or the night from Isha to the next Fajr.
public struct DayTimeline: Equatable, Sendable {
    /// The times on the line in order. The first and last are its ends.
    public let entries: [PrayerSnapshot.Entry]
    public let isNight: Bool

    /// The line that `instant` falls on. The night belongs to two civil days, so its Isha is yesterday's before
    /// Fajr, and its Fajr is tomorrow's after Isha.
    public init(snapshot: PrayerSnapshot, at instant: Date) {
        if let isha = snapshot.overnightIsha(at: instant) {
            entries = [.init(slot: .isha, time: isha), .init(slot: .fajr, time: snapshot.schedule.fajr)]
            isNight = true
        } else if instant >= snapshot.schedule.isha, snapshot.next.prayer == .fajr {
            entries = [.init(slot: .isha, time: snapshot.schedule.isha), .init(slot: .fajr, time: snapshot.next.time)]
            isNight = true
        } else {
            entries = snapshot.entries
            isNight = false
        }
    }

    /// How far along the line an instant is, from 0 at its start to 1 at its end. Instants outside take its ends.
    public func position(of instant: Date) -> Double {
        guard let start = entries.first?.time, let end = entries.last?.time, end > start else { return 0 }
        return min(max(instant.timeIntervalSince(start) / end.timeIntervalSince(start), 0), 1)
    }
}

public extension UpcomingPrayer {
    /// Whether the prayer began within the last minute. A Mac that wakes long after a prayer has missed it.
    func hasJustBegun(at instant: Date) -> Bool {
        (0 ..< 60).contains(instant.timeIntervalSince(time))
    }
}
