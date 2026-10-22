//
//  OnboardingCatalog+Noor.swift
//  ThawabForGod
//

import Foundation

/// **The file to edit** (plan D2): Noor's onboarding, page by page, for iPhone, iPad and Mac.
///
/// Add, remove or reorder a row; re-aim a camera by changing its `focus` (tune it with the DEBUG
/// focus editor, `-onboardingFocusEditor <screenshot>`, and paste the literal it copies); show a
/// page on fewer platforms with `platforms:`. A page added after the first release gets
/// `since: currentVersion + 1`, and `currentVersion` goes up with it — that is what shows it to
/// existing readers as What's New.
///
/// The screenshots are the AnimationOnboarding mocks until O5 generates the real ones, which is
/// why `screenshot(_:on:)` names a per-device file; once O5's imagesets carry idiom variants it
/// returns the bare name.
nonisolated struct NoorOnboardingCatalog: OnboardingCatalog {
    let currentVersion = 1

    func allPages(for platform: OnboardingPlatform) -> [OnboardingPage] {
        [
            OnboardingPage(
                id: "welcome", kind: .welcome, phase: nil,
                title: .onboardingWelcomeTitle, subtitle: .onboardingWelcomeBody,
                screenshot: screenshot("home", on: platform)
            ),

            // ① Settings
            OnboardingPage(
                id: "language", kind: .languageFormat, phase: .settings,
                title: .onboardingLanguageTitle, subtitle: .onboardingLanguageBody,
                screenshot: screenshot("home", on: platform)
            ),
            OnboardingPage(
                id: "theme", kind: .theme, phase: .settings,
                title: .onboardingThemeTitle, subtitle: .onboardingThemeBody,
                screenshot: screenshot("home", on: platform)
            ),

            // ② Permissions
            OnboardingPage(
                id: "location", kind: .location, phase: .permissions,
                title: .onboardingLocationTitle, subtitle: .onboardingLocationBody,
                screenshot: screenshot("home", on: platform),
                focus: platform == .phone ? Self.phoneNextPrayerCard : .none
            ),
            OnboardingPage(
                id: "method", kind: .calculationMethod, phase: .permissions,
                title: .onboardingMethodTitle, subtitle: .onboardingMethodBody,
                screenshot: screenshot("home", on: platform)
            ),
            OnboardingPage(
                id: "notifications", kind: .notifications, phase: .permissions,
                title: .onboardingNotificationsTitle, subtitle: .onboardingNotificationsBody,
                screenshot: screenshot("home", on: platform)
            ),
            OnboardingPage(
                id: "loginItem", kind: .loginItem, phase: .permissions, platforms: .mac,
                title: .onboardingLoginItemTitle, subtitle: .onboardingLoginItemBody,
                screenshot: screenshot("home", on: platform),
                // The menu bar, top right. Absolute: macOS does not mirror its menu bar.
                focus: .corner(.topRight, scale: 2)
            ),

            // ③ Features
            OnboardingPage(
                id: "mushaf", kind: .feature(.mushaf), phase: .features,
                title: .onboardingMushafTitle, subtitle: .onboardingMushafBody,
                screenshot: screenshot("quran", on: platform)
            ),
            OnboardingPage(
                id: "quran", kind: .feature(.quran), phase: .features,
                title: .onboardingQuranTitle, subtitle: .onboardingQuranBody,
                screenshot: screenshot("quran", on: platform),
                focus: .corner(.top, scale: 1.3)
            ),
            OnboardingPage(
                id: "hadith", kind: .feature(.hadith), phase: .features,
                title: .onboardingHadithTitle, subtitle: .onboardingHadithBody,
                screenshot: screenshot("home", on: platform)
            ),
            OnboardingPage(
                id: "calendar", kind: .feature(.calendar), phase: .features,
                title: .onboardingCalendarTitle, subtitle: .onboardingCalendarBody,
                screenshot: screenshot("home", on: platform)
            ),
            OnboardingPage(
                id: "adhkar", kind: .feature(.adhkar), phase: .features,
                title: .onboardingAdhkarTitle, subtitle: .onboardingAdhkarBody,
                screenshot: screenshot("adhkar", on: platform),
                focus: .corner(.top, scale: 1.25)
            ),
            OnboardingPage(
                id: "widgets", kind: .widgets, phase: .features,
                title: .onboardingWidgetsTitle, subtitle: .onboardingWidgetsBody,
                screenshot: screenshot("home", on: platform)
            ),

            OnboardingPage(
                id: "ready", kind: .ready, phase: nil,
                title: .onboardingReadyTitle, subtitle: .onboardingReadyBody,
                screenshot: screenshot("home", on: platform)
            ),
        ]
    }

    /// The O1 mock for this device. O5 replaces the body with `OnboardingScreenshotID(name)`.
    private func screenshot(_ name: String, on platform: OnboardingPlatform) -> OnboardingScreenshotID {
        OnboardingScreenshotID("Preview/\(platform.rawValue)-\(name)")
    }

    /// Home's next-prayer card on the iPhone mock, spotlit — the card the reader's position sets.
    private static let phoneNextPrayerCard = OnboardingFocus.rect(
        UnitRect(x: 0.04, y: 0.25, w: 0.92, h: 0.28), padding: 0.02, spotlight: true
    )
}
