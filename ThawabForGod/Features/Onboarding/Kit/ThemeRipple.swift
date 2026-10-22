//
//  ThemeRipple.swift
//  ThawabForGod
//

import SwiftUI

/// The coordinate space the ripple's origin is measured in: the whole onboarding.
let onboardingCoordinateSpace = "onboarding"

/// One theme change, told as a circle (plan §2, "theme ripple"): from where the reader tapped, a
/// circle of the new colour grows until it covers the screen; the change is applied underneath
/// it; then the circle fades, revealing the screen already in its new theme. The change is never
/// seen half-done.
struct ThemeRippleEvent: Identifiable {
    let id = UUID()
    /// In `onboardingCoordinateSpace`.
    let origin: CGPoint
    /// The colour the circle is drawn in — the new background for an appearance change, the new
    /// accent, faintly, for an accent change.
    let color: Color
    /// Applies the choice. Called once, when the circle covers the screen.
    let apply: () -> Void
}

extension View {
    /// Plays `event` over this view, then clears it. Under Reduce Motion there is no circle: the
    /// choice is applied inside a short cross-fade.
    func themeRipple(_ event: Binding<ThemeRippleEvent?>, reduceMotion: Bool) -> some View {
        overlay {
            if let current = event.wrappedValue {
                ThemeRippleOverlay(event: current, reduceMotion: reduceMotion) {
                    event.wrappedValue = nil
                }
                .id(current.id)
            }
        }
        .coordinateSpace(.named(onboardingCoordinateSpace))
    }
}

private struct ThemeRippleOverlay: View {
    let event: ThemeRippleEvent
    let reduceMotion: Bool
    let finished: () -> Void

    @State private var growth: CGFloat = 0
    @State private var opacity: Double = 1

    var body: some View {
        GeometryReader { proxy in
            // Far enough to reach the farthest corner from the origin.
            let reach = [
                CGPoint.zero,
                CGPoint(x: proxy.size.width, y: 0),
                CGPoint(x: 0, y: proxy.size.height),
                CGPoint(x: proxy.size.width, y: proxy.size.height),
            ].map { hypot($0.x - event.origin.x, $0.y - event.origin.y) }.max() ?? 0

            Circle()
                .fill(event.color)
                .frame(width: reach * 2, height: reach * 2)
                .scaleEffect(growth)
                .position(event.origin)
                .opacity(reduceMotion ? 0 : opacity)
        }
        // Absolute coordinates: the origin was measured as a point on the screen.
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard !reduceMotion else {
                withAnimation(.easeInOut(duration: 0.3)) { event.apply() }
                finished()
                return
            }
            withAnimation(.easeOut(duration: 0.42)) { growth = 1 }
            try? await Task.sleep(for: .milliseconds(420))
            event.apply()
            withAnimation(.easeIn(duration: 0.35)) { opacity = 0 }
            try? await Task.sleep(for: .milliseconds(350))
            finished()
        }
    }
}
