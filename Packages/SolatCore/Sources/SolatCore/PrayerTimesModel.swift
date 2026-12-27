import Foundation
import Observation
import os
#if canImport(AppKit)
    import AppKit
#endif

/// The app's source of truth for preferences and the current prayer snapshot.
///
/// The model reloads when preferences change, when the next prayer begins, when the day or time zone changes,
/// and when the Mac wakes, so the menu bar and window stay current without polling.
@MainActor
@Observable
public final class PrayerTimesModel {
    public private(set) var snapshot: PrayerSnapshot?
    public private(set) var isLoading = false
    public private(set) var lastError: (any Error)?

    public var preferences: PrayerPreferences {
        didSet {
            guard preferences != oldValue else { return }
            store.save(preferences)
            // The old snapshot describes a different place or method, so don't keep showing it.
            snapshot = nil
            onPreferencesChange?()
            reloadInBackground()
        }
    }

    /// Called as soon as the preferences change, before the new schedule loads.
    @ObservationIgnored var onPreferencesChange: (() -> Void)?
    /// Called after each load, whether or not it succeeded.
    @ObservationIgnored var onReload: (() -> Void)?

    @ObservationIgnored private let service: PrayerScheduleService
    @ObservationIgnored private let store: any PreferencesStoring
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var loadGeneration = 0
    @ObservationIgnored private var transitionTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [(NotificationCenter, any NSObjectProtocol)] = []

    public init(
        service: PrayerScheduleService = PrayerScheduleService(),
        store: any PreferencesStoring = UserDefaultsPreferencesStore(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.service = service
        self.store = store
        self.now = now
        preferences = store.load()
    }

    /// Begins observing system events and loads the first snapshot. Safe to call more than once.
    public func start() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            observe(name, on: center)
        }
        #if canImport(AppKit)
            observe(NSWorkspace.didWakeNotification, on: NSWorkspace.shared.notificationCenter)
        #endif
        reloadInBackground()
    }

    public func reloadInBackground(refresh: Bool = false) {
        Task { await reload(refresh: refresh) }
    }

    /// Loads a new snapshot, cancelling any load in flight. Pass `refresh` to re-download a published timetable.
    public func reload(refresh: Bool = false) async {
        loadTask?.cancel()
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        let task = Task { await performLoad(refresh: refresh, generation: generation) }
        loadTask = task
        await task.value
    }

    /// Another day's schedule at the saved location, such as tomorrow's. Today's is in ``snapshot``.
    public func schedule(daysFromToday offset: Int) async throws -> PrayerSchedule {
        if offset == 0, let snapshot {
            return snapshot.schedule
        }
        return try await service.schedule(daysFromToday: offset, at: now(), preferences: preferences)
    }

    /// Midday on the civil day `offset` days from today at the location, for titling that day.
    public func midday(daysFromToday offset: Int) -> Date {
        PrayerScheduleService.midday(daysAfter: offset, from: now(), in: preferences.scheduleTimeZone)
    }

    /// The schedules for the week or month `offset` periods from the current one at the saved location.
    public func schedules(
        for period: SchedulePeriod,
        offset: Int,
        firstWeekday: Int
    ) async throws -> PeriodSchedules {
        try await service.schedules(
            for: period, offset: offset, at: now(), preferences: preferences, firstWeekday: firstWeekday
        )
    }

    /// Every civil day of the week or month `offset` periods from the current one, for titling it before it loads.
    public func dates(in period: SchedulePeriod, offset: Int, firstWeekday: Int) -> [LocalDate] {
        let dates = try? PrayerScheduleService.dates(
            in: period, offset: offset, from: now(), in: preferences.scheduleTimeZone, firstWeekday: firstWeekday
        )
        return dates ?? []
    }

    /// How many periods from the current one the period containing `date` is.
    public func offset(of date: LocalDate, for period: SchedulePeriod, firstWeekday: Int) -> Int {
        PrayerScheduleService.offset(
            of: date, for: period, from: now(), in: preferences.scheduleTimeZone, firstWeekday: firstWeekday
        )
    }

    private func performLoad(refresh: Bool, generation: Int) async {
        let result: Result<PrayerSnapshot, any Error>
        do {
            result = try await .success(service.snapshot(at: now(), preferences: preferences, refresh: refresh))
        } catch {
            result = .failure(error)
        }
        // A newer load superseded this one; its result wins.
        guard generation == loadGeneration else { return }
        isLoading = false
        switch result {
        case let .success(snapshot):
            self.snapshot = snapshot
            lastError = nil
            scheduleTransition(at: snapshot.next.time)
        case let .failure(error):
            Logger.schedule.error("Schedule lookup failed: \(String(describing: error))")
            lastError = error
        }
        onReload?()
    }

    /// Reloads just after the next prayer begins so "current" and "next" advance on their own.
    private func scheduleTransition(at date: Date) {
        transitionTask?.cancel()
        let delay = max(date.timeIntervalSince(now()), 0) + 1
        transitionTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            await self?.reload()
        }
    }

    private func observe(_ name: Notification.Name, on center: NotificationCenter) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reloadInBackground() }
        }
        observers.append((center, token))
    }
}
