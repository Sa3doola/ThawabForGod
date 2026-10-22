//
//  OnboardingCameraMathTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

struct OnboardingCameraMathTests {

    /// A phone-shaped frame, so a bug that swaps width and height cannot hide behind a square.
    private let width = 400.0
    private let height = 800.0
    private let maxScale = 3.0

    private func transform(_ focus: OnboardingFocus) -> OnboardingCameraMath.Transform {
        OnboardingCameraMath.transform(for: focus, width: width, height: height, maxScale: maxScale)
    }

    private func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, padding: Double = 0) -> OnboardingFocus {
        .rect(UnitRect(x: x, y: y, w: w, h: h), padding: padding)
    }

    // MARK: Identity

    @Test func noFocusIsTheIdentity() {
        #expect(transform(.none) == .identity)
    }

    @Test func theFullRectIsTheIdentity() {
        #expect(transform(rect(0, 0, 1, 1)) == .identity)
    }

    /// With the default padding the full rect asks for a scale below 1; the camera never moves out.
    @Test func theCameraNeverZoomsOut() {
        #expect(transform(.rect(.full)) == .identity)
    }

    // MARK: Corners

    @Test(arguments: [
        (UnitPosition.topLeft, 200.0, 400.0),
        (UnitPosition.topRight, -200.0, 400.0),
        (UnitPosition.bottomLeft, 200.0, -400.0),
        (UnitPosition.bottomRight, -200.0, -400.0),
    ])
    func eachCornerSlidesTheScreenToThatCorner(corner: UnitPosition, offsetX: Double, offsetY: Double) {
        let result = transform(.corner(corner, scale: 2))
        #expect(result.scale == 2)
        #expect(abs(result.offsetX - offsetX) < 1e-9)
        #expect(abs(result.offsetY - offsetY) < 1e-9)
    }

    /// A corner is "scale about this point": the point itself must not move. At scale 2 about the
    /// top-right, the screen's top-right corner stays at (width, 0).
    @Test func aCornerKeepsItsPointStill() {
        let result = transform(.corner(.topRight, scale: 2))
        // Scaled about the centre, then offset: x' = (x − w/2)·s + w/2 + offsetX.
        let x = (width - width / 2) * result.scale + width / 2 + result.offsetX
        let y = (0 - height / 2) * result.scale + height / 2 + result.offsetY
        #expect(abs(x - width) < 1e-9)
        #expect(abs(y - 0) < 1e-9)
    }

    @Test func aCornerBelowScaleOneIsTheIdentity() {
        #expect(transform(.corner(.topLeft, scale: 0.5)) == .identity)
    }

    // MARK: Scale

    @Test func aTinyRectStopsAtMaxScale() {
        #expect(transform(rect(0.5, 0.5, 0.01, 0.01)).scale == maxScale)
    }

    /// The tighter axis wins: a wide, short rect is limited by its width.
    @Test func theRectFitsOnItsTighterAxis() {
        #expect(transform(rect(0.25, 0.4, 0.5, 0.1)).scale == 2)
    }

    @Test func paddingIsAddedOnBothSides() {
        #expect(transform(rect(0.25, 0.25, 0.5, 0.5)).scale == 2)
        // 0.5 + 2 × 0.1 = 0.7 → 1/0.7.
        let padded = transform(rect(0.25, 0.25, 0.5, 0.5, padding: 0.1))
        #expect(abs(padded.scale - 1 / 0.7) < 1e-9)
        #expect(transform(rect(0.25, 0.25, 0.5, 0.5, padding: 0.25)).scale == 1)
    }

    @Test func aCentredRectNeedsNoOffset() {
        let result = transform(rect(0.25, 0.25, 0.5, 0.5))
        #expect(result.offsetX == 0)
        #expect(result.offsetY == 0)
    }

    // MARK: Clamp

    /// At scale 2 the content overhangs by half the frame each side, and no further.
    @Test(arguments: [
        ("left", 0.0, 0.25, 200.0, 0.0),
        ("right", 0.8, 0.25, -200.0, 0.0),
    ])
    func theClampHoldsAtTheSideEdges(edge: String, x: Double, y: Double, offsetX: Double, offsetY: Double) {
        let result = transform(rect(x, y, 0.2, 0.5))
        #expect(result.scale == 2, "\(edge)")
        #expect(result.offsetX == offsetX, "\(edge)")
        #expect(result.offsetY == offsetY, "\(edge)")
    }

    @Test(arguments: [
        ("top", 0.0, 400.0),
        ("bottom", 0.8, -400.0),
    ])
    func theClampHoldsAtTheTopAndBottomEdges(edge: String, y: Double, offsetY: Double) {
        let result = transform(rect(0.25, y, 0.5, 0.2))
        #expect(result.scale == 2, "\(edge)")
        #expect(result.offsetX == 0, "\(edge)")
        #expect(result.offsetY == offsetY, "\(edge)")
    }

    @Test func anUnclampedOffsetIsExact() {
        // Centre at (0.4, 0.5), scale 2: (0.5 − 0.4) × 400 × 2 = 80, well inside the 200 limit.
        let result = transform(rect(0.3, 0.25, 0.2, 0.5))
        #expect(abs(result.offsetX - 80) < 1e-9)
    }

    // MARK: Direction

    /// Screenshot coordinates are absolute. The math takes no layout direction, so a rect on the
    /// screenshot's left always slides the screenshot right (positive x), in Arabic as in English —
    /// the view applies it with the direction pinned (see `OnboardingCamera`).
    @Test func screenshotCoordinatesAreNotMirrored() {
        #expect(transform(rect(0, 0.25, 0.5, 0.5)).offsetX > 0)
        #expect(transform(rect(0.5, 0.25, 0.5, 0.5)).offsetX < 0)
    }

    // MARK: Degenerate sizes

    @Test func anEmptyFrameIsTheIdentity() {
        let result = OnboardingCameraMath.transform(
            for: rect(0, 0, 0.5, 0.5), width: 0, height: 800, maxScale: maxScale
        )
        #expect(result == .identity)
    }

    @Test func aZeroSizedRectStopsAtMaxScale() {
        #expect(transform(rect(0.5, 0.5, 0, 0)).scale == maxScale)
    }
}

struct OnboardingFocusShotsTests {

    @Test func noneIsOneWholeShot() {
        #expect(OnboardingFocus.none.shots == [.whole])
    }

    @Test func aCornerIsTheRectScalingAboutItLeavesOnScreen() {
        let shot = OnboardingFocus.corner(.bottomRight, scale: 4).shots[0]
        #expect(shot.rect == UnitRect(x: 0.75, y: 0.75, w: 0.25, h: 0.25))
        #expect(shot.padding == 0)
    }

    @Test func stopsFlattenInOrderWithTheirHolds() {
        let focus = OnboardingFocus.stops([
            .init(focus: .rect(UnitRect(x: 0, y: 0, w: 0.5, h: 0.5), spotlight: true), hold: .seconds(1)),
            .init(focus: .none, hold: .milliseconds(500)),
        ])
        let shots = focus.shots
        #expect(shots.count == 2)
        #expect(shots[0].spotlight)
        #expect(shots[0].hold == .seconds(1))
        #expect(shots[1] == OnboardingCameraShot(rect: .full, padding: 0, spotlight: false, hold: .milliseconds(500)))
    }

    /// A nested path keeps its own holds; the outer stop's hold only fills in a shot that has none.
    @Test func nestedStopsKeepTheirOwnHolds() {
        let inner = OnboardingFocus.stops([.init(focus: .none, hold: .seconds(2))])
        let focus = OnboardingFocus.stops([
            .init(focus: inner, hold: .seconds(9)),
            .init(focus: .corner(.top, scale: 2), hold: .seconds(3)),
        ])
        #expect(focus.shots.map(\.hold) == [.seconds(2), .seconds(3)])
    }

    @Test func emptyStopsAreOneWholeShot() {
        #expect(OnboardingFocus.stops([]).shots == [.whole])
    }

    @Test func aStillFrameShowsTheFirstStop() {
        let focus = OnboardingFocus.stops([
            .init(focus: .corner(.topLeft, scale: 2), hold: .seconds(1)),
            .init(focus: .none, hold: .seconds(1)),
        ])
        let still = OnboardingCameraMath.transform(for: focus, width: 400, height: 800, maxScale: 3)
        #expect(still.scale == 2)
    }
}
