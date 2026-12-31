public extension ScheduleSource {
    /// The Malaysian zone of a published timetable, or `nil` for a calculated schedule.
    var zone: TimetableZone? {
        switch self {
        case .calculated: nil
        case let .bundled(_, zone, _), let .onlineEdition(_, _, zone, _), let .published(_, zone, _): zone
        }
    }
}
