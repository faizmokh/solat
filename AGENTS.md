# Working on Solat

Solat is a macOS SwiftUI app for Muslim prayer times. Data comes from [SolatKit](../solatkit), a local package dependency of `Packages/SolatCore`. Open `Solat.xcworkspace`. See the [README](README.md) for architecture.

## Where to make changes

- Views and scenes go in `Solat/` (app target, synchronized folder: no project edits needed for new files). The app target defaults to `MainActor` isolation.
- Logic, persistence and anything testable goes in `Packages/SolatCore`. Keep `SolatCore` free of SwiftUI.
- The `solat` command-line tool is in `SolatCLI/`. Its parsing and output are in `SolatCore`. Its JSON is a public format: add fields freely, but raise `PrayerReport.currentVersion` when changing or removing one.
- User-facing strings belong in the app target so they land in `Localizable.xcstrings`. Map SolatCore enums and errors to text in `Solat/Support/`.

## Behavior to preserve

- Format prayer times in `schedule.timeZone`, never the Mac's time zone.
- Coordinates stay on device. Don't send them anywhere; SolatKit resolves Malaysian zones locally.
- Follow the macOS HIG: standard scenes and menus, system fonts and semantic colors, SF Symbols, keyboard shortcuts for menu commands, accessibility labels on icon-only buttons.

## Before finishing a change

1. `make format` then `make lint` (SwiftFormat 0.63.0 and SwiftLint 0.65.1 via mise, strict mode).
2. `make test` builds the app and runs the core suite. `make core-test` is faster when only `SolatCore` changed.
