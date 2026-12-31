import AppKit
import Observation
import SolatCore

/// What the notch shows, and how large it is while showing it.
@Observable
final class NotchState {
    enum Mode: Equatable {
        /// The next prayer on either side of the camera.
        case resting
        /// The day's timeline, while the pointer is over the notch.
        case expanded
        /// A prayer whose time has just begun.
        case announcing(UpcomingPrayer)
    }

    var mode = Mode.resting
    /// The camera housing's own size, which nothing may be drawn behind.
    var housing = CGSize.zero

    static let wingWidth: CGFloat = 52

    var size: CGSize {
        size(in: mode)
    }

    /// How far the shoulders curve out on each side, beyond ``size``.
    var flare: CGFloat {
        flare(in: mode)
    }

    var cornerRadius: CGFloat {
        switch mode {
        case .resting: 12
        case .expanded: 30
        case .announcing: 26
        }
    }

    func flare(in mode: Mode) -> CGFloat {
        switch mode {
        case .resting: 8
        case .expanded: 14
        case .announcing: 12
        }
    }

    func size(in mode: Mode) -> CGSize {
        switch mode {
        case .resting:
            CGSize(width: housing.width + 2 * Self.wingWidth, height: housing.height)
        case .expanded:
            CGSize(width: max(housing.width + 2 * Self.wingWidth, 420), height: housing.height + 152)
        case .announcing:
            CGSize(width: max(housing.width + 2 * Self.wingWidth, 330), height: housing.height + 56)
        }
    }
}

extension NSScreen {
    /// The camera housing at the top of a MacBook's display, in screen coordinates, or nil without one.
    var housingFrame: CGRect? {
        guard safeAreaInsets.top > 0, let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea,
              right.minX > left.maxX
        else { return nil }
        return CGRect(x: left.maxX, y: frame.maxY - safeAreaInsets.top,
                      width: right.minX - left.maxX, height: safeAreaInsets.top)
    }
}
