//
//  OnboardingCameraMath.swift
//  ThawabForGod
//

import Foundation

/// Turns a shot into a scale and an offset — the whole of the camera, as arithmetic.
///
/// The kit scaled about an anchor, which can only push the screenshot away from one point and
/// leaves the rest to trial and error. This fits a rectangle instead: scale until the rectangle
/// (plus its padding) fills the frame, then slide its centre to the frame's centre. Both are
/// animatable, so a move between any two shots is one interpolation.
///
/// Pure and in Domain so every case can be tested without drawing anything, and so the focus
/// editor, the layouts and the tests can never disagree about where a rectangle lands.
nonisolated enum OnboardingCameraMath {
    struct Transform: Equatable, Sendable {
        /// Never below 1: the camera only ever moves in.
        var scale: Double
        /// In points, applied after scaling about the centre.
        var offsetX: Double
        var offsetY: Double

        static let identity = Transform(scale: 1, offsetX: 0, offsetY: 0)
    }

    /// The transform that frames `shot` in a view `width` × `height` points.
    ///
    /// - `scale = min(1/(w+2p), 1/(h+2p), maxScale)`, never below 1.
    /// - `offset = (0.5 − centre) · size · scale`, clamped so the screen's edge never comes inside
    ///   the frame: scaled about the centre, the content overhangs by `(scale − 1) · size / 2` on
    ///   each side, and that is as far as it may slide.
    ///
    /// No layout direction goes in: screenshot coordinates are absolute (see `UnitRect`).
    static func transform(
        for shot: OnboardingCameraShot,
        width: Double,
        height: Double,
        maxScale: Double
    ) -> Transform {
        guard width > 0, height > 0 else { return .identity }
        let padding = max(shot.padding, 0)
        let fitWidth = max(shot.rect.w + 2 * padding, .ulpOfOne)
        let fitHeight = max(shot.rect.h + 2 * padding, .ulpOfOne)
        let scale = max(1, min(1 / fitWidth, 1 / fitHeight, maxScale))

        let limitX = (scale - 1) * width / 2
        let limitY = (scale - 1) * height / 2
        let offsetX = (0.5 - shot.rect.midX) * width * scale
        let offsetY = (0.5 - shot.rect.midY) * height * scale
        return Transform(
            scale: scale,
            offsetX: min(max(offsetX, -limitX), limitX),
            offsetY: min(max(offsetY, -limitY), limitY)
        )
    }

    /// The first shot of `focus`: what a still frame of the page shows.
    static func transform(
        for focus: OnboardingFocus,
        width: Double,
        height: Double,
        maxScale: Double
    ) -> Transform {
        transform(for: focus.shots[0], width: width, height: height, maxScale: maxScale)
    }
}
