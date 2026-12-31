import SwiftUI

/// Copies the command that installs `solat`. The sandbox keeps the app from writing to `/usr/local/bin` itself.
struct CommandLineToolSection: View {
    @State private var copied = false

    var body: some View {
        Section {
            LabeledContent("Install solat") {
                Button(copied ? "Copied" : "Copy Install Command") {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(Self.installCommand, forType: .string)
                }
            }
        } header: {
            Text("Command Line Tool")
        } footer: {
            Text("Paste the command into Terminal. Then scripts and launchers can run solat to read prayer times.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private static var installCommand: String {
        let tool = Bundle.main.bundleURL.appending(path: "Contents/MacOS/solat-cli").path(percentEncoded: false)
        let quoted = "'" + tool.replacing("'", with: #"'\''"#) + "'"
        return "sudo mkdir -p /usr/local/bin && sudo ln -sf \(quoted) /usr/local/bin/solat"
    }
}
