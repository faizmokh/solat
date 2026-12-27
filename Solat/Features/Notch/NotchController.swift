import AppKit
import SolatCore
import SwiftUI

/// Owns the panel that extends a MacBook's notch. Without a notch, such as with the lid closed, there is no
/// panel, and the menu bar item is still there.
final class NotchController {
    private let model: PrayerTimesModel
    private let openTimetable: () -> Void
    private let openSettings: () -> Void

    private let state = NotchState()
    private var panel: NSPanel?
    private var housing = CGRect.zero
    private var isPointerInside = false
    private var pointerTask: Task<Void, Never>?
    private var announcementTask: Task<Void, Never>?
    private var resizeTask: Task<Void, Never>?

    init(model: PrayerTimesModel, openTimetable: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.model = model
        self.openTimetable = openTimetable
        self.openSettings = openSettings
    }

    /// Matches the panel to the displays in use now. Call it again when they change.
    func update() {
        guard let frame = NSScreen.screens.lazy.compactMap(\.housingFrame).first else {
            close()
            return
        }
        housing = frame
        state.housing = frame.size
        let panel = panel ?? makePanel()
        self.panel = panel
        (panel.contentView as? NotchContainerView)?.canvasSize = canvasSize
        panel.setFrame(panelFrame(for: state.mode), display: true)
        panel.orderFrontRegardless()
    }

    func close() {
        for task in [pointerTask, announcementTask, resizeTask] {
            task?.cancel()
        }
        panel?.close()
        panel = nil
        isPointerInside = false
        state.mode = .resting
    }

    /// Shows that a prayer's time has begun for a few seconds, unless the timeline is already open.
    func announce(_ prayer: UpcomingPrayer) {
        guard panel != nil, state.mode != .expanded else { return }
        show(.announcing(prayer))
        announcementTask?.cancel()
        announcementTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, let self, case .announcing = state.mode else { return }
            show(.resting)
        }
    }

    /// Opens the timeline on a click or from VoiceOver. No pointer will leave in the second case, so it closes itself.
    private func expand() {
        show(.expanded)
        guard !isPointerInside else { return }
        pointerTask?.cancel()
        pointerTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, let self, state.mode == .expanded else { return }
            show(.resting)
        }
    }

    // MARK: - Pointer

    /// Waits a moment both ways, so crossing the notch to reach a menu doesn't open it, and slipping off its edge
    /// doesn't close it.
    private func pointerChanged(isInside: Bool) {
        isPointerInside = isInside
        pointerTask?.cancel()
        pointerTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(isInside ? 150 : 250))
            guard !Task.isCancelled, let self else { return }
            if isPointerInside {
                show(.expanded)
            } else if state.mode == .expanded {
                show(.resting)
            }
        }
    }

    // MARK: - Panel

    private func show(_ mode: NotchState.Mode) {
        guard let panel, state.mode != mode else { return }
        resizeTask?.cancel()
        // The panel never covers more of the screen than it has to, since it takes the clicks meant for whatever is
        // behind it. It grows before the shape does, with room for the spring to overshoot, and fits it once it rests.
        let target = panelFrame(for: mode)
        let room = CGRect(x: target.minX - Self.overshoot, y: target.minY - Self.overshoot,
                          width: target.width + 2 * Self.overshoot, height: target.height + Self.overshoot)
        panel.setFrame(panel.frame.union(room), display: true)

        // Both are springs, so a change of mind part-way carries on from the shape's own speed and position.
        let animation: Animation = mode == .resting ? .smooth(duration: 0.3)
            : .spring(response: 0.42, dampingFraction: 0.74)
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : animation) {
            state.mode = mode
        }
        resizeTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(mode == .resting ? 500 : 900))
            guard !Task.isCancelled, let self, let panel = self.panel else { return }
            panel.setFrame(target, display: true)
            // A pointer resting in the room just given up has left, though it hasn't moved.
            if isPointerInside, !target.insetBy(dx: -1, dy: -1).contains(NSEvent.mouseLocation) {
                pointerChanged(isInside: false)
            }
        }
    }

    private static let overshoot: CGFloat = 16

    /// Room for the largest shape, the timeline, with its overshoot.
    private var canvasSize: CGSize {
        let frame = panelFrame(for: .expanded)
        return CGSize(width: frame.width + 2 * Self.overshoot, height: frame.height + Self.overshoot)
    }

    private func panelFrame(for mode: NotchState.Mode) -> CGRect {
        let size = state.size(in: mode)
        let width = size.width + 2 * state.flare(in: mode)
        return CGRect(x: housing.midX - width / 2, y: housing.maxY - size.height, width: width, height: size.height)
    }

    private func makePanel() -> NSPanel {
        let panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        panel.level = .statusBar
        // On every desktop, but not over full-screen apps, where the menu bar is hidden too.
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isExcludedFromWindowsMenu = true
        panel.animationBehavior = .none

        let actions = NotchActions(
            expand: { [weak self] in self?.expand() },
            openTimetable: { [weak self] in self?.leave(for: self?.openTimetable) },
            openSettings: { [weak self] in self?.leave(for: self?.openSettings) }
        )
        let view = NotchHostingView(
            rootView: AnyView(NotchView(state: state, actions: actions).environment(model).prayerTimeFormat(for: model))
        )
        view.sizingOptions = []
        // The panel overlaps the menu bar and housing by design. Left on, the safe area changes as the panel resizes.
        view.safeAreaRegions = []
        view.pointerChanged = { [weak self] in self?.pointerChanged(isInside: $0) }

        panel.contentView = NotchContainerView(canvas: view)
        return panel
    }

    private func leave(for action: (() -> Void)?) {
        pointerTask?.cancel()
        show(.resting)
        action?()
    }
}

/// What the notch's controls do.
struct NotchActions {
    let expand: () -> Void
    let openTimetable: () -> Void
    let openSettings: () -> Void
}

private final class NotchPanel: NSPanel {
    /// AppKit would otherwise move the panel down, out of the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to _: NSScreen?) -> NSRect {
        frameRect
    }
}

/// Holds the notch's view at one size, centred at the top, while the panel around it grows and shrinks. If the view
/// were resized with the panel, the shape would slide sideways as it opens, and AppKit throws when a hosting view asks
/// for new constraints too often during an animation.
private final class NotchContainerView: NSView {
    private let canvas: NSView

    var canvasSize = CGSize.zero {
        didSet { placeCanvas() }
    }

    init(canvas: NSView) {
        self.canvas = canvas
        super.init(frame: .zero)
        autoresizesSubviews = false
        addSubview(canvas)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        placeCanvas()
    }

    private func placeCanvas() {
        canvas.frame = CGRect(x: (bounds.width - canvasSize.width) / 2, y: bounds.height - canvasSize.height,
                              width: canvasSize.width, height: canvasSize.height)
    }
}

/// Tracks the pointer while other apps are active, which SwiftUI's `onHover` doesn't promise to do.
private final class NotchHostingView: NSHostingView<AnyView> {
    var pointerChanged: ((Bool) -> Void)?
    private var pointerArea: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        guard pointerArea == nil else { return }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self)
        addTrackingArea(area)
        pointerArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        if event.trackingArea === pointerArea {
            pointerChanged?(true)
        }
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        if event.trackingArea === pointerArea {
            pointerChanged?(false)
        }
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }
}
