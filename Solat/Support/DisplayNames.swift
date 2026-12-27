import SolatCore
import SwiftUI

/// Malaysia calls the prayers Subuh, Zuhur, Asar and Isyak, whatever language the Mac is in.
enum PrayerNames {
    static var usesMalay: Bool {
        Locale.current.region?.identifier == "MY"
    }
}

extension TimeSlot {
    var title: LocalizedStringResource {
        if PrayerNames.usesMalay {
            return malayTitle
        }
        return switch self {
        case .fajr: "Fajr"
        case .sunrise: "Sunrise"
        case .dhuhr: "Dhuhr"
        case .asr: "Asr"
        case .maghrib: "Maghrib"
        case .isha: "Isha"
        }
    }

    private var malayTitle: LocalizedStringResource {
        switch self {
        case .fajr: "Subuh"
        case .sunrise: "Syuruk"
        case .dhuhr: "Zuhur"
        case .asr: "Asar"
        case .maghrib: "Maghrib"
        case .isha: "Isyak"
        }
    }

    var systemImage: String {
        switch self {
        case .fajr: "sun.horizon"
        case .sunrise: "sunrise"
        case .dhuhr: "sun.max"
        case .asr: "sun.min"
        case .maghrib: "sunset"
        case .isha: "moon.stars"
        }
    }
}

extension Prayer {
    var title: LocalizedStringResource {
        TimeSlot(self).title
    }

    var systemImage: String {
        TimeSlot(self).systemImage
    }

    /// Three upper-case letters, short enough for the menu bar.
    var shortTitle: LocalizedStringResource {
        if PrayerNames.usesMalay {
            return switch self {
            case .fajr: "SUB"
            case .dhuhr: "ZUH"
            case .asr: "ASR"
            case .maghrib: "MAG"
            case .isha: "ISY"
            }
        }
        return switch self {
        case .fajr: "FAJ"
        case .dhuhr: "DHU"
        case .asr: "ASR"
        case .maghrib: "MAG"
        case .isha: "ISH"
        }
    }
}

extension CalculationMethod {
    var title: LocalizedStringResource {
        switch self {
        case .jakim: "JAKIM e-Solat"
        case .waktuSolat: "Waktu Solat"
        case .muslimWorldLeague: "Muslim World League"
        case .egyptian: "Egyptian General Authority of Survey"
        case .karachi: "University of Islamic Sciences, Karachi"
        case .northAmerica: "Islamic Society of North America"
        case .singapore: "Majlis Ugama Islam Singapura"
        case .ummAlQura: "Umm al-Qura University, Makkah"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .jakim:
            "Official JAKIM times for your Malaysian zone. Each month is downloaded once, then works offline."
        case .waktuSolat:
            "JAKIM times from the Waktu Solat community mirror. Use this if e-Solat is unavailable."
        default:
            "Calculated on this Mac from your coordinates. Works offline anywhere in the world."
        }
    }
}

extension AsrMethod {
    var title: LocalizedStringResource {
        switch self {
        case .standard: "Standard (Shafiʿi, Maliki, Hanbali)"
        case .hanafi: "Hanafi"
        }
    }
}

extension TimeFormat {
    var title: LocalizedStringResource {
        switch self {
        case .system: "System default"
        case .twelveHour: "12-hour"
        case .twentyFourHour: "24-hour"
        }
    }
}

extension AlertSound {
    var title: LocalizedStringResource {
        switch self {
        case .system: "System default"
        case .adhan: "Adhan (Madinah)"
        case .none: "None"
        }
    }
}

extension ScheduleSource {
    /// The Malaysian zone of a published timetable, or `nil` for a calculated schedule.
    var zone: TimetableZone? {
        switch self {
        case .calculated: nil
        case let .bundled(_, zone, _), let .onlineEdition(_, _, zone, _), let .published(_, zone, _): zone
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .calculated:
            "Calculated on this Mac"
        case let .bundled(authority, zone, year):
            "\(authority) timetable for \(zone.code), \(year.formatted(.number.grouping(.never)))"
        case let .onlineEdition(authority, _, zone, retrievedAt):
            "\(authority) timetable for \(zone.code), updated \(retrievedAt.formatted(.relative(presentation: .named)))"
        case let .published(provider, zone, retrievedAt):
            "\(provider.title) for zone \(zone.code), updated \(retrievedAt.formatted(.relative(presentation: .named)))"
        }
    }
}

extension PrayerSchedule {
    /// The place with its zone, such as "Kuala Lumpur · WLY01", or the zone alone when the place has no name.
    func placeName(for location: PrayerLocation) -> String {
        let name = shortPlaceName(for: location)
        guard let zone = source.zone, name != zone.code else { return name }
        return "\(name) · \(zone.code)"
    }

    /// The place, such as "Kuala Lumpur". Settings saves "Current Location" when Apple can't name the place;
    /// the zone code says more than that.
    func shortPlaceName(for location: PrayerLocation) -> String {
        guard let zone = source.zone else { return location.name }
        // The fallback is saved in the language of the time, so it is matched in English as well as today's.
        let fallbacks = ["Current Location", String(localized: "Current Location")]
        return fallbacks.contains(location.name) ? zone.code : location.name
    }
}

extension TimetableProvider {
    var title: LocalizedStringResource {
        switch self {
        case .eSolat: "JAKIM e-Solat"
        case .waktuSolat: "Waktu Solat"
        }
    }
}

extension PrayerSchedule {
    /// JAKIM's Hijri date, such as "1448-06-26", written out as "26 Jamadilakhir 1448" with JAKIM's month names.
    var hijriDisplayDate: String? {
        guard let hijriDate else { return nil }
        guard let hijri else { return hijriDate }
        return "\(hijri.day) \(hijri.month) \(hijri.year)"
    }

    /// JAKIM's Hijri date split into its day, month name and year, or `nil` when there is none to read.
    var hijri: HijriDate? {
        guard let parts = hijriDate?.split(separator: "-").compactMap({ Int($0) }),
              parts.count == 3, (1 ... 12).contains(parts[1])
        else { return nil }
        return HijriDate(day: parts[2], month: Self.hijriMonths[parts[1] - 1], year: parts[0])
    }

    private static let hijriMonths = [
        "Muharam", "Safar", "Rabiulawal", "Rabiulakhir", "Jamadilawal", "Jamadilakhir",
        "Rejab", "Syaaban", "Ramadan", "Syawal", "Zulkaedah", "Zulhijah"
    ]
}

/// A Hijri date as JAKIM publishes it, with the month named.
struct HijriDate: Equatable {
    let day: Int
    let month: String
    let year: Int
}
