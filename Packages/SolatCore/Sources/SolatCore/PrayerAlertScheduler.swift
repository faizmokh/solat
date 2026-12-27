import Foundation
import Observation
import os

public enum AlertAuthorization: Sendable {
    case notDetermined, denied, authorized
}

/// The system's notification centre. Abstracted so scheduling can be tested, and so its text stays in the app.
@MainActor
public protocol PrayerAlertCenter: AnyObject {
    func authorization() async -> AlertAuthorization
    func requestAuthorization() async -> AlertAuthorization
    func removeAllPending()
    /// Makes `alerts` the pending ones, and withdraws delivered alerts that have expired. Stops when cancelled.
    func replacePending(with alerts: [PrayerAlert], location: PrayerLocation, sound: AlertSound) async
}

/// Keeps the coming days' prayer alerts pending with the system, so they arrive even when the app is closed.
@MainActor
@Observable
public final class PrayerAlertScheduler {
    public private(set) var authorization = AlertAuthorization.notDetermined

    public var preferences: NotificationPreferences {
        didSet {
            guard preferences != oldValue else { return }
            store.save(preferences)
            clear()
            replan()
            if preferences.isEnabled, !oldValue.isEnabled {
                Task { await requestAuthorization() }
            }
        }
    }

    @ObservationIgnored private let model: PrayerTimesModel
    @ObservationIgnored private let center: any PrayerAlertCenter
    @ObservationIgnored private let store: any NotificationPreferencesStoring
    @ObservationIgnored private let service: PrayerScheduleService
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var planTask: Task<Void, Never>?
    @ObservationIgnored private var needsClearing = false
    @ObservationIgnored private var isRequesting = false

    public init(
        model: PrayerTimesModel,
        center: any PrayerAlertCenter,
        store: any NotificationPreferencesStoring = UserDefaultsNotificationPreferencesStore(),
        service: PrayerScheduleService = PrayerScheduleService(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.model = model
        self.center = center
        self.store = store
        self.service = service
        self.now = now
        preferences = store.load()
    }

    /// Plans again whenever the model reloads: at launch, each prayer, day and clock changes, and on wake.
    public func start() {
        model.onPreferencesChange = { [weak self] in self?.clear() }
        model.onReload = { [weak self] in self?.replan() }
        Task { await refreshAuthorization() }
    }

    /// Checks whether the user has changed the permission in System Settings, and asks if they never answered.
    public func refreshAuthorization() async {
        let current = await center.authorization()
        if current == .notDetermined, preferences.isEnabled {
            await requestAuthorization()
        } else {
            update(current)
        }
    }

    /// Replaces the pending alerts. If no schedule can be looked up, the ones already pending stay.
    public func replan() {
        let previous = planTask
        previous?.cancel()
        planTask = Task {
            // Let a cancelled plan stop touching the notification centre first.
            await previous?.value
            guard !Task.isCancelled else { return }
            if needsClearing {
                center.removeAllPending()
                needsClearing = false
            }
            await plan()
        }
    }

    /// Waits for the latest plan, including any that replaces it meanwhile, for tests.
    func waitForPlan() async {
        while let task = planTask {
            await task.value
            if task == planTask {
                return
            }
        }
    }

    /// Withdraws pending alerts at once, because they describe another place, method or choice of prayers.
    private func clear() {
        planTask?.cancel()
        needsClearing = true
        center.removeAllPending()
    }

    private func requestAuthorization() async {
        guard !isRequesting else { return }
        isRequesting = true
        defer { isRequesting = false }
        await update(center.requestAuthorization())
    }

    private func update(_ authorization: AlertAuthorization) {
        guard authorization != self.authorization else { return }
        self.authorization = authorization
        // The system refuses alerts added before permission was given.
        if authorization == .authorized {
            replan()
        }
    }

    private func plan() async {
        guard preferences.isEnabled else { return }
        let prayerPreferences = model.preferences
        do {
            let schedules = try await service.schedules(
                forDays: PrayerAlertPlanner.days, from: now(), preferences: prayerPreferences
            )
            guard !Task.isCancelled else { return }
            let alerts = PrayerAlertPlanner.alerts(for: schedules, preferences: preferences, after: now())
            await center.replacePending(
                with: alerts, location: prayerPreferences.location, sound: preferences.sound
            )
        } catch {
            guard !Task.isCancelled else { return }
            Logger.notifications.error("Keeping existing alerts; lookup failed: \(String(describing: error))")
        }
    }
}
