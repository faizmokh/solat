import SolatCore
import SwiftUI

extension View {
    /// Shows the next prayer around the MacBook's notch while the setting is on. Like the other modifiers on the
    /// menu bar label, it sits there because that view exists for as long as the app runs.
    func extendsNotch(with model: PrayerTimesModel) -> some View {
        modifier(NotchModifier(model: model))
    }
}

private struct NotchModifier: ViewModifier {
    let model: PrayerTimesModel
    @AppStorage(DefaultsKey.showsInNotch) private var showsInNotch = false
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @State private var controller: NotchController?

    func body(content: Content) -> some View {
        content
            .onChange(of: showsInNotch, initial: true) { update() }
            .onChange(of: model.snapshot?.next) { previous, _ in
                if let previous, previous.hasJustBegun(at: .now) {
                    controller?.announce(previous)
                }
            }
            .onReceive(NotificationCenter.default.publisher(
                for: NSApplication.didChangeScreenParametersNotification
            )) { _ in
                controller?.update()
            }
    }

    private func update() {
        guard showsInNotch else {
            controller?.close()
            controller = nil
            return
        }
        let controller = controller ?? NotchController(model: model) {
            openWindow(id: WindowID.main)
            NSApp.activate()
        } openSettings: {
            openSettings()
            NSApp.activate()
        }
        self.controller = controller
        controller.update()
    }
}
