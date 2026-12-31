import Foundation
import SolatCore

/// Turns lookup and location errors into sentences that say what happened and what to do next.
enum ErrorMessage {
    static func text(for error: any Error) -> LocalizedStringResource {
        if let error = error as? PrayerTimesError {
            return text(for: error)
        }
        if let error = error as? LocationError {
            return text(for: error)
        }
        if error is URLError {
            return "Solat couldn’t reach the timetable service. Check your internet connection and try again."
        }
        return "Something went wrong while loading prayer times. Try again."
    }

    private static func text(for error: PrayerTimesError) -> LocalizedStringResource {
        switch error {
        case .invalidCoordinates:
            "The saved coordinates aren’t valid. Update your location in Settings."
        case .outsideZoneCoverage:
            "This location is outside the Malaysian prayer zones. Choose a calculation method in Settings."
        case let .ambiguousZone(zones):
            "This location is on the border of zones \(codes(zones)). Choose a nearby place in Settings."
        case .timetableUnavailable:
            "Times for this date haven’t been published yet. Try again later, or choose a calculation method."
        case .invalidTimetable:
            "The downloaded timetable couldn’t be verified. Try again later."
        case let .httpStatus(code):
            "The timetable service returned an error (\(code)). Try again later."
        case .unresolvedSolarEvents:
            "At this latitude the sun doesn’t rise or set enough today to calculate every prayer."
        case .zoneMappingUnavailable:
            "Solat couldn’t read its zone map. Reinstalling Solat may fix this."
        case .invalidDate, .invalidConfiguration, .invalidZoneCode:
            "Solat couldn’t look up prayer times with the current settings."
        }
    }

    private static func codes(_ zones: [TimetableZone]) -> String {
        zones.map(\.code).formatted(.list(type: .or))
    }

    private static func text(for error: LocationError) -> LocalizedStringResource {
        switch error {
        case .denied:
            "Allow location access for Solat in System Settings > Privacy & Security > Location Services."
        case .unavailable:
            "Your location couldn’t be determined. Try again, or search for a place."
        case .busy:
            "Solat is already finding your location."
        }
    }
}
