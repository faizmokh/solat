import SwiftUI

extension FormatStyle where Self == Date.FormatStyle {
    /// "Mon, 7 December", or "Mon 7 Dec" when abbreviated.
    static func dayAndMonth(in timeZone: TimeZone, abbreviated: Bool = false) -> Date.FormatStyle {
        Date.FormatStyle(timeZone: timeZone).weekday(.abbreviated).day().month(abbreviated ? .abbreviated : .wide)
    }
}
