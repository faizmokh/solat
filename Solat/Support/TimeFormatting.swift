import Foundation
import SolatCore
import SwiftUI

extension FormatStyle where Self == Date.FormatStyle {
    /// A short time such as "1:15 PM" or "13:15", shown in the schedule's time zone rather than the Mac's.
    /// `Text` takes the hour cycle and the time zone from the environment instead, even when the style has its own.
    /// `prayerTimeFormat(for:)` sets both.
    static func prayerTime(in timeZone: TimeZone) -> Date.FormatStyle {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = timeZone
        return style
    }

    /// A time without AM or PM, such as "1:15" or "13:15", for places too tight for ``prayerTime(in:)`` where the
    /// prayer's name says which half of the day it is.
    static func clockTime(in timeZone: TimeZone) -> Date.FormatStyle {
        Date.FormatStyle(timeZone: timeZone).hour(.defaultDigits(amPM: .omitted)).minute()
    }

    static func scheduleDate(in timeZone: TimeZone) -> Date.FormatStyle {
        var style = Date.FormatStyle(date: .complete, time: .omitted)
        style.timeZone = timeZone
        return style
    }
}

/// A prayer time split into its digits and its AM or PM, as ``prayerTime(in:)`` writes them.
struct PrayerTimeParts {
    let digits: String
    /// "AM" or "PM" in the locale's wording, or nil on the 24-hour clock.
    let dayPeriod: String?
    /// Some languages, such as Korean, write it before the digits.
    let isDayPeriodFirst: Bool

    init(_ time: Date, in timeZone: TimeZone, locale: Locale) {
        let text = Date.FormatStyle.prayerTime(in: timeZone).locale(locale).attributedStyle.format(time)
        let period = text.runs.first { $0.dateField == .amPM }?.range
        var digits = text
        if let period {
            digits.removeSubrange(period)
        }
        self.digits = String(digits.characters).trimmingCharacters(in: .whitespaces)
        dayPeriod = period.map { String(text[$0].characters) }
        isDayPeriodFirst = period?.lowerBound == text.startIndex
    }
}

extension View {
    /// Shows the dates and times in this view in the prayer location's time zone, on the 12- or 24-hour clock chosen
    /// in Settings.
    func prayerTimeFormat(for model: PrayerTimesModel) -> some View {
        modifier(PrayerTimeFormatModifier(model: model))
    }
}

private struct PrayerTimeFormatModifier: ViewModifier {
    let model: PrayerTimesModel
    @AppStorage(DefaultsKey.timeFormat) private var timeFormat = TimeFormat.system
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        // `transformEnvironment` would leave an inactive window showing the old format until it is focused.
        content
            .environment(\.locale, timeFormat.locale(basedOn: locale))
            .environment(\.timeZone, model.snapshot?.schedule.timeZone ?? model.preferences.scheduleTimeZone)
    }
}

extension PrayerSchedule {
    /// Midday on the schedule's civil date, suitable for formatting the date itself.
    var middayDate: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = DateComponents(year: date.year, month: date.month, day: date.day, hour: 12)
        return calendar.date(from: components) ?? dhuhr
    }
}
