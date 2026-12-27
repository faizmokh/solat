import SolatCore
import SwiftUI

enum MenuBarDisplay: String, CaseIterable {
    case standard, fullName, countdown, timeOnly, countdownOnly, icon, adaptive

    var title: LocalizedStringResource {
        switch self {
        case .standard: "Abbreviation and time"
        case .fullName: "Prayer and time"
        case .countdown: "Abbreviation and countdown"
        case .timeOnly: "Time only"
        case .countdownOnly: "Countdown only"
        case .icon: "Icon only"
        case .adaptive: "Adaptive"
        }
    }
}

struct MenuBarLabel: View {
    let model: PrayerTimesModel
    @AppStorage(DefaultsKey.menuBarDisplay) private var display = MenuBarDisplay.standard
    @AppStorage(DefaultsKey.countdownThreshold) private var threshold = 15
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        if let snapshot = model.snapshot {
            switch display {
            case .adaptive, .countdown, .countdownOnly:
                TimelineView(.everyMinute) { context in
                    label(snapshot, at: context.date)
                }
            default:
                label(snapshot, at: .now)
            }
        } else {
            Image(systemName: "moon.stars").accessibilityLabel(Text("Solat"))
        }
    }

    private func label(_ snapshot: PrayerSnapshot, at now: Date) -> some View {
        let next = snapshot.next
        let time = Text(next.time, format: .prayerTime(in: snapshot.schedule.timeZone))
        let full = Text("\(Text(next.prayer.title)) \(time)")
        let short = Text(next.prayer.shortTitle)
        let style = display == .adaptive && next.minutesRemaining(at: now) <= threshold ? .countdown : display
        let remaining = next.remainingText(at: now)
        let spokenTime = next.time.formatted(.prayerTime(in: snapshot.schedule.timeZone).locale(locale))
        let spoken = "\(String(localized: next.prayer.title)) \(spokenTime)"
        return Group {
            switch style {
            case .standard, .adaptive: condensed(Text("\(short) \(time)"), spoken: spoken)
            case .fullName: condensed(full, spoken: spoken)
            case .timeOnly: condensed(time, spoken: spoken)
            case .icon: Image(systemName: next.prayer.systemImage)
            case .countdown: condensed(Text("\(short) \(remaining)"), spoken: spoken)
            case .countdownOnly: condensed(Text(verbatim: remaining), spoken: spoken)
            }
        }
        .accessibilityLabel(full)
    }

    /// `MenuBarExtra` shows text in the standard menu bar font whatever its modifiers say, so narrower text has to be
    /// drawn as an image. The renderer starts from a default environment, hence the locale and time zone. VoiceOver
    /// reads the image's own description and ignores `accessibilityLabel`.
    private func condensed(_ text: Text, spoken: String) -> Image {
        let content = text
            .font(.system(size: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .medium).width(.condensed))
            .monospacedDigit()
            .foregroundStyle(.black)
            .fixedSize()
            .environment(\.locale, locale)
            .environment(\.timeZone, timeZone)
        let image = NSImage.menuBarTemplate(of: content)
        image.accessibilityDescription = spoken
        return Image(nsImage: image)
    }
}

private extension NSImage {
    /// Draws a view for both standard and Retina displays, as a template so the menu bar picks its color.
    static func menuBarTemplate(of content: some View) -> NSImage {
        let renderer = ImageRenderer(content: content)
        let image = NSImage()
        for scale in [1.0, 2.0] {
            renderer.scale = scale
            guard let cgImage = renderer.cgImage else { continue }
            let representation = NSBitmapImageRep(cgImage: cgImage)
            representation.size = NSSize(width: Double(cgImage.width) / scale, height: Double(cgImage.height) / scale)
            image.addRepresentation(representation)
            image.size = representation.size
        }
        image.isTemplate = true
        return image
    }
}
