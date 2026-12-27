import SolatCore
import SwiftUI

/// View menu commands: switching between week and month in the focused window, moving through them, and
/// refreshing the timetable.
struct PrayerCommands: Commands {
    let model: PrayerTimesModel
    @FocusedBinding(\.periodOffset) private var offset
    @FocusedBinding(\.schedulePeriod) private var period

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Button("By Week") {
                period = .week
            }
            .keyboardShortcut("1")
            .disabled(period == nil)

            Button("By Month") {
                period = .month
            }
            .keyboardShortcut("2")
            .disabled(period == nil)

            Divider()

            Button(period == .month ? "This Month" : "This Week") {
                offset = 0
            }
            .keyboardShortcut("t")
            .disabled(offset == nil || offset == 0)

            Button(period == .month ? "Previous Month" : "Previous Week") {
                if let offset {
                    self.offset = offset - 1
                }
            }
            .keyboardShortcut(.leftArrow)
            .disabled(offset == nil)

            Button(period == .month ? "Next Month" : "Next Week") {
                if let offset {
                    self.offset = offset + 1
                }
            }
            .keyboardShortcut(.rightArrow)
            .disabled(offset == nil)

            Divider()

            Button("Refresh Prayer Times") {
                Task { await model.reload(refresh: true) }
            }
            .keyboardShortcut("r")
            .disabled(model.isLoading)

            Divider()
        }
    }
}
