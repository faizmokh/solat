# Solat

A macOS prayer times app built on [SolatKit](../solatkit). It shows the next prayer in the menu bar, a week or a month of times in a window, and supports both JAKIM's published Malaysian timetables and calculated times worldwide.

## Requirements

- Xcode 27 or later, macOS 15 or later
- A SolatKit checkout next to this repository, at `../solatkit`
- [mise](https://mise.jdx.dev) for the pinned SwiftFormat 0.63.0 and SwiftLint 0.65.1

## Getting started

Open `Solat.xcworkspace` (not the project: the workspace also exposes the SolatCore package so its tests run from the **Solat** scheme), select the **Solat** scheme and **My Mac**, and run. Signing uses *Sign to Run Locally*; set a development team before distributing.

| Command | What it does |
| --- | --- |
| `make format` | Format all Swift sources |
| `make lint` | Check formatting and run SwiftLint in strict mode |
| `make test` | Build the app and run the `SolatCoreTests` suite through Xcode |
| `make core-test` | Run the core tests with `swift test`, without building the app |
| `make check` | Lint and test, as before a commit |

## Architecture

```
Solat/                    App target: SwiftUI scenes and views only
  App/                    SolatApp (Window, MenuBarExtra, Settings scenes) and menu commands
  Features/Timetable/     Main window: a week or month of times, with today marked
  Features/Today/         One day's times as rows, shown in the menu bar window
  Features/MenuBar/       Status item label and its popover window
  Features/Notch/         Optional panel around a MacBook's notch: next prayer, day timeline, prayer time
  Features/Location/      The location menu shared by both windows, and the current-location update
  Features/Notifications/ Hands prayer alerts to macOS and opens the timetable when one is clicked
  Features/CommandLine/   Publishes settings for the command-line tool and offers its install command
  Features/Settings/      General (method, Asr), Notifications, Location and Advanced (command-line tool) tabs
  Resources/              Third-party notices
  Support/                Display names, error messages, formatting, preview data
SolatCLI/                 The `solat` command-line tool, embedded in the app as Contents/MacOS/solat-cli
Packages/SolatCore/       Domain layer, tested with Swift Testing
  PrayerPreferences       Location, method and Asr rule, mapped to SolatKit's PrayerMethod
  PrayerScheduleService   Today's schedule plus the next prayer, crossing midnight when needed
  SchedulePeriod          A week's or month's schedules at the location
  DayTimeline             A line to scale: Fajr to Isha by day, Isha to the next Fajr by night
  TimeFormat              System, 12-hour or 24-hour clock, applied to a locale
  SharedSettings          The copy of the settings that the command-line tool reads from the app group
  PrayerReport            The command-line tool's JSON and text output
  PrayerTimesModel        @Observable @MainActor state; reloads on prayer transitions, day/time-zone changes and wake
  PrayerAlertPlanner      Turns schedules into the coming week's alerts
  PrayerAlertScheduler    Notification preferences and permission; replans when the model reloads
  CurrentLocationProvider One-shot CoreLocation fix; coordinates never leave the Mac
  PlaceSearchModel        Search by town or city name: suggestions as you type, then the place's coordinates and time zone
Config/Solat.entitlements App Sandbox with outgoing network, location and the app group
Solat.xctestplan          Test plan for the Solat scheme (runs SolatCoreTests)
```

The app target uses Xcode's synchronized folders, so new files under `Solat/` are picked up without editing the project. Views depend on `SolatCore` only; `SolatCore` re-exports SolatKit's schedule types.

### Design notes

- **Times are shown in the schedule's time zone**, not the Mac's: Malaysian timetables always use `Asia/Kuala_Lumpur`, calculated schedules use the location's zone. SwiftUI's `Text` ignores a format style's own time zone, so each scene sets the environment's with `prayerTimeFormat(for:)`.
- **No polling.** The model sleeps until the next prayer starts, and reloads on `NSCalendarDayChanged`, time zone and clock changes, and wake from sleep. Views use `TimelineView(.everyMinute)` for countdowns and prayer highlights.
- **Preferences** are a single `Codable` value in `UserDefaults`. Missing or unknown fields decode to defaults, so adding a setting never resets the rest.
- **Strings** are localized through `Solat/Localizable.xcstrings`, which Xcode fills in on build.

## Human Interface Guidelines

- Standard scenes: one main `Window`, a `MenuBarExtra` with a window-style popover, and a `Settings` scene with toolbar tabs (⌘,).
- Refresh is in the toolbar and the View menu (⌘R). The main window remembers its size and has a minimum content size.
- System fonts, semantic colors and SF Symbols throughout, so Dark Mode, increased contrast and accent colors work automatically. Times use monospaced digits.
- Rows combine into single VoiceOver elements with "Current prayer" or "Next prayer" values.
- Location is optional and requested only when the user clicks **Use Current Location**. Settings → Location also finds a place by name with MapKit, which sends Apple the typed text and nothing saved.

### Menu bar

Open the menu bar item to see the next prayer countdown and switch between Today and Tomorrow. The status item always follows the next prayer, even when browsing Tomorrow. In Settings → General → Menu Bar, choose an abbreviation and time (default), full prayer name and time, abbreviation and countdown, time only, countdown only, icon only, or Adaptive. Adaptive switches from time to countdown 5, 10, 15 (default), 30 or 60 minutes before prayer.

### Notch

Off until turned on in Settings → General → Notch. On a MacBook with a notch, the next prayer's abbreviation and time sit on either side of the camera, and the time becomes a countdown shortly before the prayer (15 minutes, or the threshold chosen for the menu bar's Adaptive style). Point to it to see the day as a timeline from Fajr to Isha, or after Isha the night until the next Fajr. It also opens for a few seconds when a prayer begins. It is a non-activating panel on the display with the notch, isn't shown over full-screen apps, and covers about 60 points of the menu bar on each side. The menu bar item stays, and is all there is on a display without a notch.

### Notifications

Off until turned on in Settings → Notifications, which is when macOS asks for permission. Each prayer can be switched off, with an optional reminder 5, 10, 15 or 30 minutes before. Choose the system sound or silent notifications.

Alerts are scheduled with macOS for up to 7 days (64 at most), so they arrive while Solat is closed; open it at least once a week to extend them, or turn on Settings → General → Open at login, which starts Solat in the menu bar without its window. They are planned again at launch, at each prayer, on day, clock and time zone changes, and on wake. Changing the location or method withdraws them at once. If a lookup fails, the pending ones stay.

### Appearance

The timetable uses a standard toolbar: the window title is the week or month shown. The countdown to the next prayer is at the bottom right. The place and its JAKIM zone are at the bottom left, in a menu that can use the current location or open Location settings; the menu bar popover has the same menu. Today's row is a raised pane with larger times, and the next prayer is the only filled time. Times follow the Mac's 12- or 24-hour clock, with AM/PM on a 12-hour one; Settings → General → Display → Time format can always use either. The menu bar popover shows the same countdown beside the next prayer.

## Command-line tool

`solat` prints prayer times for the location, method and time format chosen in the app, so launchers such as Alfred and Raycast, and your own scripts, can use them. It looks times up itself, so Solat doesn't have to be running, but open Solat once first so it can publish its settings. The Homebrew cask installs it. Otherwise, copy the install command from Settings → Advanced.

```
solat next           # Asar 4:40 PM (1h 20m)
solat today --json
solat month --json
```

`solat today --json` prints:

```json
{
  "current" : "dhuhr",
  "location" : { "name" : "Kuala Lumpur", "timeZone" : "Asia/Kuala_Lumpur", "zone" : "WLY01" },
  "method" : "jakim",
  "next" : {
    "displayTime" : "4:40 PM",
    "id" : "asr",
    "minutesRemaining" : 80,
    "name" : "Asar",
    "time" : "2026-12-28T16:40:00+08:00"
  },
  "today" : {
    "date" : "2026-12-28",
    "hijriDate" : "1448-07-18",
    "times" : [ { "displayTime" : "6:04 AM", "id" : "fajr", "name" : "Subuh", "time" : "2026-12-28T06:04:00+08:00" } ]
  },
  "version" : 1
}
```

`times` has all six entries, including `sunrise`. `next` has only the next prayer, and `month` lists its days under `days`. Use `id` in scripts, since `name` and `displayTime` follow the Mac's language and region. Fields without a value are left out: `current` between sunrise and Dhuhr, `zone` and `hijriDate` for calculated times. New fields may appear, and `version` goes up if an existing one changes. Coordinates are never printed. Errors go to standard error with a nonzero exit status.

The tool isn't sandboxed and keeps its own copy of downloaded timetables in `~/Library/Caches/SolatKit`. The app stays the owner of the settings and publishes a copy to the app group `96ZJY6AYCD.com.faizmokh.Solat`. To distribute under another team, change that prefix in both entitlements files and in `SharedSettingsStore`.

## Installation and updates

After the first public release and tap update, install on macOS 15 or later with
`brew install --cask faizmokh/tap/solat`. Release builds offer **Check for Updates…**
in the Solat menu and in the menu bar item's Settings and More menu. Sparkle asks about automatic
checks. To upgrade through Homebrew, run `brew upgrade --cask --greedy faizmokh/tap/solat`.
Debug builds skip the updater.

## Publishing a release

The feed is [appcast.xml](https://github.com/faizmokh/solat/releases/latest/download/appcast.xml).
Keep that asset on every latest public release. The release script derives the GitHub
repository from `SUFeedURL` in `Config/Info.plist`.

1. For each new version,
   increase both the marketing version (three numbers) and build number in Xcode.
   Sparkle compares build numbers, while Homebrew uses the marketing version.
2. Run `make check`. For a local rehearsal, run `make release-build` followed by
   `./Scripts/release.sh --preview`. Never publish a preview. It skips notarization.
3. Use a Mac with the Developer ID Application certificate, the original Sparkle
   signing key in Keychain under account `com.faizmokh.Solat`, and a notarytool
   Keychain profile. Keep a secure backup of the Sparkle private key outside the
   repository. The public key in Config/Info.plist must match it.
4. Run `NOTARY_PROFILE=Solat make release` (substitute your profile name). Allow
   generate_appcast to use the signing key when prompted. The script notarizes and
   staples the app, creates a ZIP, verifies its Sparkle signature and generates a
   checksummed cask. It prints the output directory and tag. Nothing is published automatically.
5. In [Solat](https://github.com/faizmokh/solat), publish a stable GitHub
   release tagged `v<version>` with both files from the printed directory's `assets/`
   folder. Leave submission.zip private. Mark the release latest and check that the
   feed and versioned ZIP download without signing in.
6. Copy the generated `Casks/solat.rb` into [faizmokh/homebrew-tap](https://github.com/faizmokh/homebrew-tap)
   at the same path. Run `brew audit --cask faizmokh/tap/solat` and
   `brew fetch --cask faizmokh/tap/solat` from a Mac with the edited tap, then commit
   and push the cask. Keep the published ZIP unchanged so both signatures and checksums stay valid.
