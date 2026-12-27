/// Keys for display preferences kept in `UserDefaults` through `@AppStorage`.
enum DefaultsKey {
    static let menuBarDisplay = "menuBarDisplay"
    static let countdownThreshold = "countdownThreshold"
    /// Whether the next prayer is shown around a MacBook's notch. Off unless the user turns it on in Settings.
    static let showsInNotch = "showsInNotch"
    /// Whether times use the Mac's clock format, or always 12-hour or 24-hour.
    static let timeFormat = "timeFormat"
    /// Whether the timetable shows the Hijri date. Off unless the user turns it on in Settings.
    static let showsHijriDate = "showsHijriDate"
    /// The Settings pane shown last, or the one a menu asked for.
    static let settingsPane = "settingsPane"
}
