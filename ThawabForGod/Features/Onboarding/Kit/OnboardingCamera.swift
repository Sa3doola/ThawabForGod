//
//  OnboardingCamera.swift
//  ThawabForGod
//

import SwiftUI

extension View {
    /// Frames `shot` by scaling and sliding this view: `OnboardingCameraMath`, applied.
    ///
    /// Where it goes is a layout's choice (plan §3.2): the iPhone and Mac layouts move the whole
    /// device, the iPad moves the screenshot inside its screen. Either way the view it is applied to
    /// must be exactly the screen's size, because the shot's rectangle is in the screen's units.
    func onboardingCamera<Page: OnboardingFlowPage>(_ context: OnboardingContext<Page>) -> some View {
        onboardingCamera(
            context.shot,
            maxScale: context.configuration.maxZoomScale,
            animation: context.zoomAnimation
        )
    }

    func onboardingCamera(_ shot: OnboardingCameraShot, maxScale: Double, animation: Animation) -> some View {
        modifier(OnboardingCameraModifier(shot: shot, maxScale: maxScale, animation: animation))
    }

    /// Dims everything outside `shot`'s rectangle and rings it, when the shot asks for a
    /// spotlight. Applied to the screenshot itself, inside the camera, so the camera scales it
    /// with the picture. The ring pulses, except under Reduce Motion.
    func onboardingSpotlight(_ shot: OnboardingCameraShot, reduceMotion: Bool) -> some View {
        modifier(OnboardingSpotlightModifier(shot: shot, reduceMotion: reduceMotion))
    }
}

// MARK: - Camera

/// **Screenshot coordinates are absolute, and SwiftUI mirrors offsets.** Under right-to-left a
/// positive `offset(x:)` moves a view *left* (measured in O1.4), which would send the camera to
/// the mirror image of every rectangle on an Arabic screen. So the transform is applied with the
/// layout direction pinned to left-to-right, and the content gets its own direction back inside —
/// a live screen in the frame (O4) still lays out in Arabic.
private struct OnboardingCameraModifier: ViewModifier {
    let shot: OnboardingCameraShot
    let maxScale: Double
    let animation: Animation

    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        content
            .environment(\.layoutDirection, layoutDirection)
            .visualEffect { [shot, maxScale] effect, proxy in
                let transform = OnboardingCameraMath.transform(
                    for: shot,
                    width: proxy.size.width,
                    height: proxy.size.height,
                    maxScale: maxScale
                )
                return effect
                    .scaleEffect(transform.scale)
                    .offset(x: transform.offsetX, y: transform.offsetY)
            }
            .environment(\.layoutDirection, .leftToRight)
            .animation(animation, value: shot)
    }
}

// MARK: - Spotlight

private struct OnboardingSpotlightModifier: ViewModifier {
    let shot: OnboardingCameraShot
    let reduceMotion: Bool

    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { proxy in
                let hole = CGRect(
                    x: shot.rect.x * proxy.size.width,
                    y: shot.rect.y * proxy.size.height,
                    width: shot.rect.w * proxy.size.width,
                    height: shot.rect.h * proxy.size.height
                )
                let radius = min(12, min(hole.width, hole.height) / 4)

                ZStack(alignment: .topLeading) {
                    SpotlightCutout(hole: hole, cornerRadius: radius)
                        .fill(theme.deviceBezel.opacity(0.55), style: FillStyle(eoFill: true))

                    SpotlightRing(cornerRadius: radius, color: theme.accent, pulses: !reduceMotion)
                        .frame(width: hole.width, height: hole.height)
                        .offset(x: hole.minX, y: hole.minY)
                }
                .opacity(shot.spotlight ? 1 : 0)
            }
            // Absolute coordinates, as the camera's.
            .environment(\.layoutDirection, .leftToRight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .animation(.easeInOut(duration: 0.5), value: shot)
        }
    }
}

/// The whole frame with a rounded hole cut in it, filled even-odd. Animatable, so moving from one
/// spotlit rectangle to the next slides the hole rather than snapping it.
private struct SpotlightCutout: Shape {
    var hole: CGRect
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get {
            AnimatablePair(
                AnimatablePair(hole.minX, hole.minY),
                AnimatablePair(hole.width, hole.height)
            )
        }
        set {
            hole = CGRect(
                x: newValue.first.first,
                y: newValue.first.second,
                width: newValue.second.first,
                height: newValue.second.second
            )
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: .continuous)
        return path
    }
}

/// The soft ring around a spotlit rectangle, breathing slowly so the eye finds it.
private struct SpotlightRing: View {
    let cornerRadius: CGFloat
    let color: Color
    let pulses: Bool

    var body: some View {
        let ring = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(color, lineWidth: 2)
        if pulses {
            ring.phaseAnimator([false, true]) { view, isBright in
                view.opacity(isBright ? 1 : 0.45)
            } animation: { _ in
                .easeInOut(duration: 1.1)
            }
        } else {
            ring
        }
    }
}
