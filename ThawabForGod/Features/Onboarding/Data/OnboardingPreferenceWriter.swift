//
//  OnboardingPreferenceWriter.swift
//  ThawabForGod
//

import Foundation

/// Hands each onboarding choice to the manager that already owns it, so it is persisted the way
/// Settings would persist it — one key, through `SettingsStore` — and the screen behind the run
/// reflects it at once.
///
/// Built at the composition root, which is the only place that holds all five owners.
@MainActor
final class OnboardingPreferenceWriter: OnboardingPreferenceWriting {
    private let theme: ThemeManager
    private let localization: LocalizationManager
    private let reminders: ReminderPreferences
    /// `nil` where the platform has no alternate icons (the Mac).
    private let appIcons: (any AppIconSwitching)?
    /// `nil` where the platform has no login items (iOS).
    private let loginItem: (any LaunchAtLoginServicing)?

    init(
        theme: ThemeManager,
        localization: LocalizationManager,
        reminders: ReminderPreferences,
        appIcons: (any AppIconSwitching)?,
        loginItem: (any LaunchAtLoginServicing)?
    ) {
        self.theme = theme
        self.localization = localization
        self.reminders = reminders
        self.appIcons = appIcons
        self.loginItem = loginItem
    }

    func select(numberSystem: NumberSystem) {
        localization.select(numberSystem: numberSystem)
    }

    func select(clockFormat: ClockFormat) {
        localization.select(clockFormat: clockFormat)
    }

    func select(appearance: AppearanceOverride) {
        theme.select(appearance: appearance)
    }

    func select(accent: AccentPalette) {
        theme.select(accent: accent)
    }

    func select(appIcon: AppIconChoice) {
        guard let appIcons, appIcons.supportsAlternateIcons else { return }
        Task {
            // A failure leaves the icon as it was, which is all a failure here can mean.
            try? await appIcons.setAlternateIconName(appIcon.alternateIconName)
        }
    }

    func setReminder(_ isEnabled: Bool, for prayer: Prayer) {
        reminders.setEnabled(isEnabled, for: prayer)
    }

    func setLaunchAtLogin(_ isEnabled: Bool) {
        // `requiresApproval` and failures surface in Settings → Mac, which reads the status fresh.
        guard let loginItem else { return }
        try? isEnabled ? loginItem.enable() : loginItem.disable()
    }
}
