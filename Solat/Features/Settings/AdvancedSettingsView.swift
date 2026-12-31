import SwiftUI

struct AdvancedSettingsView: View {
    var body: some View {
        Form {
            CommandLineToolSection()
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}
