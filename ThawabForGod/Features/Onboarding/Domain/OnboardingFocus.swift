//
//  OnboardingFocus.swift
//  ThawabForGod
//

import Foundation

/// A rectangle in unit coordinates of a screen: `(0, 0)` is the top-left corner of the screenshot,
/// `(1, 1)` the bottom-right.
///
/// Four `Double`s rather than a `CGRect`, so the catalog's focus targets are plain Domain values.
/// **The coordinates are absolute, never mirrored.** A screenshot is a picture: its top-left is
/// its top-left in Arabic too, and an Arabic screenshot was captured with its own content already
/// on the right. So there is no "leading" here, only left and right.
nonisolated struct UnitRect: Equatable, Hashable, Sendable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double

    init(x: Double, y: Double, w: Double, h: Double) {
        self.x = x
        self.y = y
        self.w = w
        self.h = h
    }

    /// The whole screen.
    static let full = UnitRect(x: 0, y: 0, w: 1, h: 1)

    var midX: Double { x + w / 2 }
    var midY: Double { y + h / 2 }
}

/// A point in the same unit coordinates as `UnitRect`, for `OnboardingFocus.corner`.
nonisolated struct UnitPosition: Equatable, Hashable, Sendable {
    var x: Double
    var y: Double

    init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    static let topLeft = UnitPosition(x: 0, y: 0)
    static let top = UnitPosition(x: 0.5, y: 0)
    static let topRight = UnitPosition(x: 1, y: 0)
    static let left = UnitPosition(x: 0, y: 0.5)
    static let center = UnitPosition(x: 0.5, y: 0.5)
    static let right = UnitPosition(x: 1, y: 0.5)
    static let bottomLeft = UnitPosition(x: 0, y: 1)
    static let bottom = UnitPosition(x: 0.5, y: 1)
    static let bottomRight = UnitPosition(x: 1, y: 1)
}

/// Where the camera looks on a page (plan §3.2). Replaces the kit's `OnboardingZoom(scale, anchor)`,
/// which could only grow the screenshot away from one point; this can fit any rectangle.
nonisolated enum OnboardingFocus: Equatable, Sendable {
    /// The whole screen, unzoomed.
    case none
    /// Fit this rectangle, with `padding` (a fraction of the screen) around it. `spotlight` dims
    /// everything outside it and rings it — a "look here".
    case rect(UnitRect, padding: Double = 0.04, spotlight: Bool = false)
    /// Zoom by `scale` keeping `point` where it is: `.corner(.topRight, scale: 2)` is the top-right
    /// quarter of the screen.
    case corner(UnitPosition, scale: Double)
    /// A camera path: each stop is shown for its `hold`, then the camera moves to the next. The last
    /// stop stays.
    case stops([Stop])

    nonisolated struct Stop: Equatable, Sendable {
        var focus: OnboardingFocus
        var hold: Duration

        init(focus: OnboardingFocus, hold: Duration) {
            self.focus = focus
            self.hold = hold
        }
    }

    /// The focus flattened to the shots the camera takes, in order. `.stops` nested inside `.stops`
    /// flatten too; an empty `.stops` is one unzoomed shot, so there is always at least one.
    var shots: [OnboardingCameraShot] {
        switch self {
        case .none:
            return [.whole]
        case .rect(let rect, let padding, let spotlight):
            return [OnboardingCameraShot(rect: rect, padding: padding, spotlight: spotlight)]
        case .corner(let point, let scale):
            // The rectangle that scaling by `scale` about `point` leaves on screen.
            let side = 1 / max(scale, 1)
            let rect = UnitRect(x: point.x * (1 - side), y: point.y * (1 - side), w: side, h: side)
            return [OnboardingCameraShot(rect: rect, padding: 0, spotlight: false)]
        case .stops(let stops):
            let shots = stops.flatMap { stop in
                stop.focus.shots.map { shot in
                    var held = shot
                    held.hold = shot.hold ?? stop.hold
                    return held
                }
            }
            return shots.isEmpty ? [.whole] : shots
        }
    }
}

/// One framing of the camera: a rectangle to fit, its padding, whether it is spotlit, and — on a
/// camera path — how long to hold it before moving on.
nonisolated struct OnboardingCameraShot: Equatable, Sendable {
    var rect: UnitRect
    var padding: Double
    var spotlight: Bool
    var hold: Duration?

    init(rect: UnitRect, padding: Double, spotlight: Bool, hold: Duration? = nil) {
        self.rect = rect
        self.padding = padding
        self.spotlight = spotlight
        self.hold = hold
    }

    /// The whole screen, no spotlight.
    static let whole = OnboardingCameraShot(rect: .full, padding: 0, spotlight: false)
}
