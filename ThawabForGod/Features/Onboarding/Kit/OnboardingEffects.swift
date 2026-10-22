//
//  OnboardingEffects.swift
//  ThawabForGod
//

import SwiftUI

extension View {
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
