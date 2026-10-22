//
//  OnboardingRepositoring.swift
//  ThawabForGod
//

import Foundation

/// Reads and writes onboarding's flow state and the preferences it seeds.
///
/// Nothing here throws. The store behind it is key/value, where a write cannot meaningfully
/// fail, and inventing an error to catch would only teach the wrong lesson.
nonisolated protocol OnboardingRepositoring: Sendable {
    /// The onboarding version the reader last finished; 0 for a first run. Read once at launch,
    /// to route (plan D8).
    var seenVersion: Int { get }

    /// Whether any onboarding has been completed.
    var hasCompletedOnboarding: Bool { get }

    /// The calculation choices onboarding seeded, if it has run.
    var seededConfig: CalculationConfig? { get }

    /// The position onboarding seeded, if it captured one.
    var seededCoordinates: Coordinates? { get }

    /// The page to resume on after a relaunch, if the run left for the Settings app.
    var resumePageID: String? { get }

    /// Records the page to resume on. Only the language step calls this, on its way out.
    func saveResumePage(_ pageID: String)

    /// Carries a first-onboarding install across: `onboardingCompleted == true` becomes version 1.
    /// Idempotent, and writes nothing on a fresh install or once migrated.
    func migrateLegacyCompletionFlag()

    /// Writes the seed, clears the resume page, then records `version` as seen.
    ///
    /// The order is part of the contract: the version goes last, so a run interrupted midway
    /// through never claims a completion it did not finish, and the user simply sees the
    /// first run again.
    ///
    /// `seed` is `nil` for a What's New run, which asks nothing about the calculation or the
    /// position and must not overwrite the answers the first run stored.
    func completeOnboarding(with seed: OnboardingSeed?, version: Int)
}

nonisolated extension OnboardingRepositoring {
    var hasCompletedOnboarding: Bool { seenVersion > 0 }
}

/// The preferences onboarding can set that belong to a manager rather than to a key: the theme,
/// the digits and hour cycle, the reminders, the app icon and the login item.
///
/// A protocol so the use case stays in Domain and testable: the app hands it an adapter over
/// `ThemeManager`, `LocalizationManager`, `ReminderPreferences`, `AppIconSwitching` and
/// `LaunchAtLoginServicing`, so a choice lands where the rest of the app already reads it — and
/// shows on Home the moment onboarding ends, rather than after a relaunch.
@MainActor
protocol OnboardingPreferenceWriting: AnyObject {
    func select(numberSystem: NumberSystem)
    func select(clockFormat: ClockFormat)
    func select(appearance: AppearanceOverride)
    func select(accent: AccentPalette)
    /// Fire and forget: iOS confirms an icon change with an alert of its own, and a failure only
    /// means the icon stayed as it was.
    func select(appIcon: AppIconChoice)
    func setReminder(_ isEnabled: Bool, for prayer: Prayer)
    func setLaunchAtLogin(_ isEnabled: Bool)
}
