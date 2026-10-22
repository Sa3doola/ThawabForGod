//
//  OnboardingEffects.swift
//  ThawabForGod
//

import SwiftUI

extension View {
    /// Scales the whole device toward the active page's zoom anchor (iPhone and Mac), on the
    /// zoom's own, slower animation rather than the page change's.
    func onboardingDeviceZoom<Page: OnboardingFlowPage>(_ context: OnboardingContext<Page>) -> some View {
        let zoom = context.zoom
        return animation(context.zoomAnimation) {
            $0.scaleEffect(zoom.scale, anchor: zoom.anchor)
        }
    }

    /// Blurs in and out once each time `trigger` changes, so a page's swap happens under the blur
    /// rather than in plain sight. Nothing at all under Reduce Motion.
    func onboardingBlurPulse(trigger: Int, radius: CGFloat, isEnabled: Bool) -> some View {
        keyframeAnimator(initialValue: CGFloat.zero, trigger: trigger) { content, blur in
            content.blur(radius: isEnabled ? blur : 0)
        } keyframes: { _ in
            CubicKeyframe(radius, duration: 0.25)
            CubicKeyframe(0, duration: 0.25)
        }
    }
}
