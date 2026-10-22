//
//  CompleteOnboardingUseCase.swift
//  ThawabForGod
//

import Foundation

/// Turns what the first run gathered into persisted preferences.
///
/// **Only what was touched** (plan D5). Every optional choice — digits, hour cycle, appearance,
/// accent, icon, each reminder, the login item — is written only if the reader moved it, and
/// through the manager that owns it, never as a key behind its back. Untouched means the device
/// keeps deciding, which is the whole rule: a stored preference outranks the device forever.
///
/// The calculation and the position are written as they always were: the method step always
/// shows an answer (the region's recommendation, preselected), and a position the reader gave is
/// an answer too.
///
/// `@MainActor` because the managers it writes through are.
@MainActor
struct CompleteOnboardingUseCase {
    private let repository: any OnboardingRepositoring
    private let preferences: (any OnboardingPreferenceWriting)?
    private let version: Int

    /// - Parameter preferences: `nil` writes only the seed and the version — today's flow, and
    ///   what the existing tests exercise.
    init(
        repository: any OnboardingRepositoring,
        preferences: (any OnboardingPreferenceWriting)? = nil,
        version: Int = 1
    ) {
        self.repository = repository
        self.preferences = preferences
        self.version = version
    }

    /// - Parameter isWhatsNew: a What's New run touched no calculation or position, so it writes
    ///   no seed — only the touched choices and the version.
    func callAsFunction(state: OnboardingState, isWhatsNew: Bool = false) {
        let draft = state.draft
        if let preferences {
            write(draft, through: preferences)
        }
        // The seed, the resume page and the version, in that order, inside the repository.
        repository.completeOnboarding(
            with: isWhatsNew ? nil : OnboardingSeed(config: state.config, coordinates: state.coordinates),
            version: version
        )
    }

    private func write(_ draft: OnboardingDraft, through preferences: any OnboardingPreferenceWriting) {
        let touched = draft.touched
        if touched.contains(.numberSystem), let value = draft.numberSystem {
            preferences.select(numberSystem: value)
        }
        if touched.contains(.clockFormat), let value = draft.clockFormat {
            preferences.select(clockFormat: value)
        }
        if touched.contains(.appearance), let value = draft.appearance {
            preferences.select(appearance: value)
        }
        if touched.contains(.accent), let value = draft.accent {
            preferences.select(accent: value)
        }
        if touched.contains(.appIcon), let value = draft.appIcon {
            preferences.select(appIcon: value)
        }
        if touched.contains(.reminders) {
            // Sorted, so the writes happen in a stable order a test can assert.
            for (prayer, isEnabled) in draft.reminders.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                preferences.setReminder(isEnabled, for: prayer)
            }
        }
        if touched.contains(.launchAtLogin), let value = draft.launchAtLogin {
            preferences.setLaunchAtLogin(value)
        }
    }
}
