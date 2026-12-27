import SolatCore
import SwiftUI

struct LocationSettingsView: View {
    @Environment(PrayerTimesModel.self) private var model
    @Environment(LocationUpdater.self) private var updater
    @State private var search = PlaceSearchModel()

    private var current: PrayerLocation {
        model.preferences.location
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Location", value: current.name)
                if let zone = model.snapshot?.schedule.source.zone {
                    LabeledContent("JAKIM zone", value: zone.code)
                }
                LabeledContent("Coordinates") {
                    Text(verbatim: Self.coordinateText(for: current))
                        .monospacedDigit()
                        .textSelection(.enabled)
                }
                LabeledContent("Time zone", value: model.preferences.scheduleTimeZone.identifier)

                HStack {
                    Button("Use Current Location") {
                        Task { await updater.useCurrentLocation(for: model) }
                    }
                    .disabled(updater.isLocating)
                    if updater.isLocating {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                if let locationError = updater.error {
                    warning(ErrorMessage.text(for: locationError))
                }
            } header: {
                Text("Current")
            } footer: {
                Text("Current Location looks up the place name with Apple. Timetables are requested by zone only.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            searchSection
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Search

    private var searchSection: some View {
        Section {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search", text: $search.query, prompt: Text("City or town"))
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    // Return takes the first match, as it would in a search field's menu.
                    .onSubmit {
                        if let first = search.suggestions.first {
                            choose(first)
                        }
                    }
                if search.status == .searching || search.isResolving {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            ForEach(search.suggestions) { suggestion in
                Button {
                    choose(suggestion)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: suggestion.title)
                        if !suggestion.subtitle.isEmpty {
                            Text(verbatim: suggestion.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(search.isResolving)
            }

            switch search.status {
            case .noResults:
                Text("No places found.")
                    .foregroundStyle(.secondary)
            case .failed:
                warning("Solat couldn’t search for places. Check your internet connection and try again.")
            case .idle, .searching:
                EmptyView()
            }
        } header: {
            Text("Search")
        } footer: {
            Text("Search looks up what you type with Apple.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func choose(_ suggestion: PlaceSuggestion) {
        Task {
            if let location = await search.location(for: suggestion) {
                model.preferences.location = location
            }
        }
    }

    private func warning(_ message: LocalizedStringResource) -> some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.yellow)
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
    }

    private static func coordinateText(for location: PrayerLocation) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(4))
        return "\(location.latitude.formatted(format)), \(location.longitude.formatted(format))"
    }
}
