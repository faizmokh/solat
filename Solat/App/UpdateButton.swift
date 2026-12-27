import Sparkle
import SwiftUI

struct UpdateButton: View {
    static let controller = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )

    @State private var canCheck = false

    var body: some View {
        Button("Check for Updates…") {
            Self.controller.checkForUpdates(nil)
        }
        .disabled(!canCheck)
        .onReceive(Self.controller.updater.publisher(for: \.canCheckForUpdates)) {
            canCheck = $0
        }
    }
}
