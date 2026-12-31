import SolatCore
import SwiftUI

/// The black shape that continues the notch. It is always dark, whatever the Mac's appearance, to match the housing.
struct NotchView: View {
    let state: NotchState
    let actions: NotchActions
    @Environment(PrayerTimesModel.self) private var model

    /// The smaller line under a headline.
    fileprivate static let captionStyle = Color.white.opacity(0.62)

    var body: some View {
        let shape = NotchShape(flare: state.flare, cornerRadius: state.cornerRadius)
        content
            .frame(width: state.size.width + 2 * state.flare, height: state.size.height, alignment: .top)
            .background(.black)
            .clipShape(shape)
            .contentShape(shape)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .environment(\.colorScheme, .dark)
    }

    /// Each mode's content keeps its final size while the shape grows or shrinks around it, so nothing stretches.
    private var content: some View {
        ZStack(alignment: .top) {
            switch state.mode {
            case .resting:
                NotchWings(snapshot: model.snapshot, expand: actions.expand)
                    .modifier(NotchContent(size: state.size(in: .resting)))
            case .expanded:
                NotchDay(actions: actions)
                    .padding(.top, state.housing.height)
                    .modifier(NotchContent(size: state.size(in: .expanded)))
            case let .announcing(prayer):
                NotchAnnouncement(prayer: prayer)
                    .padding(.top, state.housing.height)
                    .modifier(NotchContent(size: state.size(in: .announcing(prayer))))
            }
        }
    }
}

/// Fades content in once the shape has made some room for it, and out of the way at once.
private struct NotchContent: ViewModifier {
    let size: CGSize

    func body(content: Content) -> some View {
        content
            .frame(width: size.width, height: size.height, alignment: .top)
            .transition(.asymmetric(
                insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.1)),
                removal: .opacity.animation(.easeOut(duration: 0.1))
            ))
    }
}

// MARK: - Resting

/// The next prayer's short name and its time on either side of the camera. The time turns into a tinted countdown
/// as the prayer gets near, as in the menu bar's Adaptive style.
private struct NotchWings: View {
    let snapshot: PrayerSnapshot?
    let expand: () -> Void
    @AppStorage(DefaultsKey.countdownThreshold) private var threshold = 15

    var body: some View {
        Group {
            if let snapshot {
                TimelineView(.everyMinute) { tick in
                    wings(snapshot, at: tick.date)
                }
            } else {
                HStack {
                    Image(systemName: "moon.stars")
                        .frame(width: NotchState.wingWidth)
                    Spacer()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Solat"))
            }
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white)
        .frame(maxHeight: .infinity)
        .contentShape(.rect)
        .onTapGesture(perform: expand)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, expand)
    }

    private func wings(_ snapshot: PrayerSnapshot, at now: Date) -> some View {
        let next = snapshot.next
        let zone = snapshot.schedule.timeZone
        let isNear = next.minutesRemaining(at: now) <= threshold
        let value = isNear ? Text(verbatim: next.remainingText(at: now)) : Text(next.time, format: .clockTime(in: zone))
        return HStack(spacing: 0) {
            Text(next.prayer.shortTitle)
                .frame(width: NotchState.wingWidth)
            Spacer(minLength: 0)
            value
                .monospacedDigit()
                .frame(width: NotchState.wingWidth)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .foregroundStyle(isNear ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Text(next.prayer.title)) \(Text(next.time, format: .prayerTime(in: zone)))"))
    }
}

// MARK: - Prayer time

private struct NotchAnnouncement: View {
    let prayer: UpcomingPrayer
    @Environment(PrayerTimesModel.self) private var model

    var body: some View {
        let schedule = model.snapshot?.schedule
        HStack(spacing: 12) {
            Image(systemName: prayer.prayer.systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("It’s time for \(Text(prayer.prayer.title))")
                    .font(.body.weight(.semibold))
                Text(schedule?.shortPlaceName(for: model.preferences.location) ?? model.preferences.location.name)
                    .font(.subheadline)
                    .foregroundStyle(NotchView.captionStyle)
            }
            Spacer(minLength: 8)
            PrayerTimeText(time: prayer.time, timeZone: schedule?.timeZone ?? model.preferences.scheduleTimeZone)
                .font(.body.weight(.semibold))
        }
        .lineLimit(1)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Expanded

private struct NotchDay: View {
    let actions: NotchActions
    @Environment(PrayerTimesModel.self) private var model

    var body: some View {
        Group {
            if let snapshot = model.snapshot {
                TimelineView(.everyMinute) { tick in
                    let day = DayState(schedule: snapshot.schedule, snapshot: snapshot, now: tick.date)
                    VStack(spacing: 12) {
                        header(day)
                        NotchTimeline(snapshot: snapshot, now: tick.date)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    if let error = model.lastError {
                        Text(ErrorMessage.text(for: error))
                            .font(.callout)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                        Button("Try Again") { model.reloadInBackground() }
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private func header(_ day: DayState) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 1) {
                day.nextPrayerText
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .accessibilityAddTraits(.isHeader)
                let place = day.schedule.shortPlaceName(for: model.preferences.location)
                let date = Text(day.schedule.middayDate, format: .dayAndMonth(in: day.timeZone, abbreviated: true))
                Text("\(Text(verbatim: place)) · \(date)")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(NotchView.captionStyle)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Button(action: actions.openTimetable) {
                Label("Open Timetable", systemImage: "calendar")
                    .frame(width: 28, height: 28)
                    .contentShape(.rect)
            }
            .help("Open Timetable")
            Button(action: actions.openSettings) {
                Label("Settings…", systemImage: "gearshape")
                    .frame(width: 28, height: 28)
                    .contentShape(.rect)
            }
            .help("Settings…")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
    }
}

/// The day from Fajr to Isha as a line to scale, filled up to now, or after Isha the night until the next Fajr.
/// Labels alternate below and above the line, so that times close together, such as Maghrib and Isha, don't run into
/// each other.
private struct NotchTimeline: View {
    let snapshot: PrayerSnapshot
    let now: Date

    /// Room for half of the first and last labels, which are centred on the line's ends.
    private static let inset: CGFloat = 20
    private static let labelWidth: CGFloat = 64

    var body: some View {
        let timeline = DayTimeline(snapshot: snapshot, at: now)
        GeometryReader { proxy in
            let length = proxy.size.width - 2 * Self.inset
            let middle = proxy.size.height / 2
            let filled = timeline.position(of: now) * length

            Capsule()
                .fill(.white.opacity(0.25))
                .frame(width: length, height: 2)
                .position(x: Self.inset + length / 2, y: middle)
            Capsule()
                .fill(.white)
                .frame(width: filled, height: 2)
                .position(x: Self.inset + filled / 2, y: middle)

            ForEach(Array(timeline.entries.enumerated()), id: \.element.id) { index, entry in
                let center = Self.inset + timeline.position(of: entry.time) * length
                let isBelow = timeline.isNight || index.isMultiple(of: 2)
                Circle()
                    .fill(dotStyle(entry))
                    .stroke(.black, lineWidth: 2)
                    .frame(width: 8, height: 8)
                    .position(x: center, y: middle)
                label(entry, isCurrent: isCurrent(entry, isNight: timeline.isNight))
                    .frame(width: Self.labelWidth)
                    .position(x: center, y: middle + (isBelow ? 23 : -23))
            }

            Capsule()
                .fill(.white)
                .stroke(.black, lineWidth: 2)
                .frame(width: 3, height: 16)
                .position(x: Self.inset + filled, y: middle)
                .accessibilityHidden(true)
        }
    }

    private func label(_ entry: PrayerSnapshot.Entry, isCurrent: Bool) -> some View {
        let zone = snapshot.schedule.timeZone
        let isNext = isNext(entry)
        let status: DayState.Status = isCurrent ? .current : entry.time <= now ? .past : .upcoming
        return VStack(spacing: 0) {
            Text(entry.slot.title)
            Text(entry.time, format: .clockTime(in: zone))
                .monospacedDigit()
        }
        .font(.subheadline.weight(isCurrent || isNext ? .semibold : .regular))
        .foregroundStyle(labelStyle(status, isNext: isNext))
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(Text(entry.slot.title)), \(Text(entry.time, format: .prayerTime(in: zone)))"))
        .accessibilityValue(status.accessibilityText(isNext: isNext))
    }

    /// All night the prayer in progress is Isha, whichever civil day it began on.
    private func isCurrent(_ entry: PrayerSnapshot.Entry, isNight: Bool) -> Bool {
        isNight ? entry.slot == .isha : snapshot.currentSlot(at: now) == entry.slot
    }

    private func isNext(_ entry: PrayerSnapshot.Entry) -> Bool {
        entry.time == snapshot.next.time && entry.slot.prayer == snapshot.next.prayer
    }

    private func labelStyle(_ status: DayState.Status, isNext: Bool) -> AnyShapeStyle {
        if isNext {
            return AnyShapeStyle(.tint)
        }
        return status == .past ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }

    private func dotStyle(_ entry: PrayerSnapshot.Entry) -> AnyShapeStyle {
        if isNext(entry) {
            return AnyShapeStyle(.tint)
        }
        return AnyShapeStyle(entry.time <= now ? Color.white : Color(white: 0.55))
    }
}
