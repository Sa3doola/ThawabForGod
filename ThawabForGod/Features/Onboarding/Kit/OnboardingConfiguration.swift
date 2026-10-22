//
//  OnboardingConfiguration.swift
//  ThawabForGod
//

import SwiftUI

/// How the onboarding kit behaves and moves, shared by every layout.
///
/// Ported from the AnimationOnboarding kit with two of its three sections gone. **Colours** left
/// because they belong to `Theme` — the kit's `tint: .blue` would have drawn the same button in
/// all four accents. **Copy** left because a `LocalizedStringResource` default is a string the
/// String Catalog's both-languages test never sees; the buttons name their `L10nKey`s directly.
/// What is left is behaviour, motion and the device mockups' proportions, none of which is a
/// user preference, so none of it goes near `SettingsStore`.
///
/// Set it with `.onboardingConfiguration(_:)` anywhere above the flow.
nonisolated struct OnboardingConfiguration: Sendable {
    // MARK: Behaviour

    /// Shows Skip on every page except the last.
    var allowsSkip = true
    /// Turns Back into Close on the first page. Off for a first run, which must not be
    /// dismissable into an app that has no location yet.
    var allowsDismiss = false
    /// Lets the user swipe between pages (iOS; the Mac pages with the arrow keys).
    var allowsSwipe = true
    var hapticsEnabled = true

    // MARK: Motion

    /// Takes the Reduce Motion path whatever the system says. The system setting is read-only in
    /// the environment, so this is how a preview — and a UI test — reaches that path. It can only
    /// add reduction, never remove it: with the system setting on, motion stays reduced.
    var reducesMotion = false

    /// Page changes: the screenshot slide, the copy, the indicator.
    var animation: Animation = .interpolatingSpring(duration: 0.64, bounce: 0)
    /// The device zoom. Slightly slower than `animation`, so the zoom settles just after the page
    /// has slid in — which reads as a camera move rather than a jump.
    var zoomAnimation: Animation = .smooth(duration: 0.9, extraBounce: 0.04)
    /// The furthest the camera moves in, however small the rectangle it is asked to fit. Past
    /// about three times a screenshot's pixels run out and it reads as blurred.
    var maxZoomScale: Double = 3

    // MARK: Device mockups

    /// Screen aspect ratios (width / height). They match the screenshots the pipeline captures,
    /// so nothing is cropped.
    var phoneScreenAspectRatio: CGFloat = 1206 / 2622   // iPhone 17 / 16 Pro
    var padScreenAspectRatio: CGFloat = 2064 / 2752     // iPad Pro 13" portrait
    var macScreenAspectRatio: CGFloat = 1512 / 977      // MacBook Air 13"

    static let `default` = OnboardingConfiguration()
}

extension EnvironmentValues {
    @Entry var onboardingConfiguration: OnboardingConfiguration = .default
}

extension View {
    func onboardingConfiguration(_ configuration: OnboardingConfiguration) -> some View {
        environment(\.onboardingConfiguration, configuration)
    }
}
