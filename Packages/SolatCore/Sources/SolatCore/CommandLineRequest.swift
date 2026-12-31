/// What the command-line tool was asked to print.
public enum CommandLineRequest: Equatable, Sendable {
    public enum Report: String, CaseIterable, Sendable {
        case next, today, month
    }

    public struct UsageError: Error, Equatable {
        /// The argument that wasn't understood, or `nil` when the command is missing.
        public let argument: String?
    }

    case help
    case report(Report, json: Bool)

    /// - Parameter arguments: The arguments after the tool's own name.
    public init(arguments: [String]) throws {
        if arguments.contains(where: { ["help", "--help", "-h"].contains($0) }) {
            self = .help
            return
        }
        var report: Report?
        var json = false
        for argument in arguments {
            if argument == "--json" {
                json = true
            } else if report == nil, let command = Report(rawValue: argument) {
                report = command
            } else {
                throw UsageError(argument: argument)
            }
        }
        guard let report else { throw UsageError(argument: nil) }
        self = .report(report, json: json)
    }
}
