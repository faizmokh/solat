import Foundation
@testable import SolatCore
import Testing

struct TimeFormatTests {
    @Test(arguments: [
        (TimeFormat.system, "en_US", "1:15 PM"),
        (.system, "en_GB", "13:15"),
        (.twelveHour, "en_US", "1:15 PM"),
        (.twelveHour, "en_GB", "1:15 pm"),
        (.twelveHour, "ms_MY", "1:15 PTG"),
        (.twentyFourHour, "en_US", "13:15"),
        (.twentyFourHour, "ms_MY", "13:15")
    ])
    func formatsTheHour(format: TimeFormat, identifier: String, expected: String) {
        let zone = Fixtures.london.timeZone
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = zone
        style.locale = format.locale(basedOn: Locale(identifier: identifier))

        let text = Fixtures.date(2026, 6, 15, 13, 15, in: zone).formatted(style)

        // Foundation separates the marker with a narrow no-break space.
        #expect(text.replacing("\u{202F}", with: " ") == expected)
    }

    @Test(arguments: TimeFormat.allCases)
    func keepsTheLanguageAndRegion(format: TimeFormat) {
        let base = Locale(identifier: "en_US@rg=myzzzz")
        let locale = format.locale(basedOn: base)
        #expect(locale.language.languageCode == base.language.languageCode)
        #expect(locale.region == base.region)
        #expect(locale.firstDayOfWeek == base.firstDayOfWeek)
    }
}
