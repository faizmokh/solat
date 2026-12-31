import Foundation
import SolatCore

/// `solat`: prints prayer times for the location and method chosen in the app.
@main
enum SolatCLI {
    static func main() async {
        leaveSymbolicLink()
        do {
            switch try CommandLineRequest(arguments: Array(CommandLine.arguments.dropFirst())) {
            case .help:
                print(usage)
            case let .report(kind, json):
                let report = try await report(kind)
                try print(json ? report.json() : report.text())
            }
        } catch let error as CommandLineRequest.UsageError {
            let problem = error.argument.map { "Unknown argument “\($0)”.\n\n" } ?? ""
            fail(problem + usage, status: EX_USAGE)
        } catch {
            fail(String(localized: ErrorMessage.text(for: error)), status: EXIT_FAILURE)
        }
    }

    private static let usage = """
    Usage: solat <command> [--json]

    Commands:
      next     The next prayer and the time left until it
      today    Today’s times
      month    This month’s times

    Options:
      --json   Print JSON for scripts and launchers
      --help   Show this help

    The location, method and time format come from Solat’s settings.
    """

    private static func report(_ kind: CommandLineRequest.Report) async throws -> PrayerReport {
        guard let settings = loadSettings() else {
            fail("Solat’s settings couldn’t be read. Open Solat once, then try again.", status: EX_CONFIG)
        }
        let reporter = PrayerReporter(
            settings: settings,
            slotName: { String(localized: $0.title) },
            placeName: { $0.shortPlaceName(for: settings.preferences.location) }
        )
        return try await reporter.report(kind, at: Date())
    }

    private static func loadSettings() -> SharedSettings? {
        try? SharedSettingsStore()?.load()
    }

    /// Runs the tool again from inside Solat.app when it was started through a link such as `/usr/local/bin/solat`.
    /// `Bundle.main` doesn't follow links, and SolatKit's zone map and the translations are in the app's bundle.
    private static func leaveSymbolicLink() {
        guard let path = Bundle.main.executablePath,
              (try? FileManager.default.destinationOfSymbolicLink(atPath: path)) != nil,
              let target = realpath(path, nil)
        else { return }
        execv(target, CommandLine.unsafeArgv)
        free(target)
    }

    private static func fail(_ message: String, status: Int32) -> Never {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        exit(status)
    }
}
