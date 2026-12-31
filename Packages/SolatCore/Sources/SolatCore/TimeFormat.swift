import Foundation

/// How prayer times show the hour: as the Mac does, or always on a 12- or 24-hour clock.
public enum TimeFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, twelveHour, twentyFourHour

    public var id: Self {
        self
    }

    /// `base` with this format's hour cycle. Its language, region and AM/PM wording stay the same.
    public func locale(basedOn base: Locale) -> Locale {
        let hourCycle: Locale.HourCycle
        switch self {
        case .system: return base
        case .twelveHour: hourCycle = .oneToTwelve
        case .twentyFourHour: hourCycle = .zeroToTwentyThree
        }
        var components = Locale.Components(locale: base)
        components.hourCycle = hourCycle
        return Locale(components: components)
    }
}
