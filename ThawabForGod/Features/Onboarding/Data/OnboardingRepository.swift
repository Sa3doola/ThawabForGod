//
//  OnboardingRepository.swift
//  ThawabForGod
//

import Foundation

/// Onboarding's flow state and seeded preferences, on top of `SettingsStore`.
///
/// `SettingsStore` and not SwiftData: these are user preferences, and the project keeps every
/// preference behind that one store so Settings has a single place to read them from later.
///
/// Note what is *not* written here. `numberSystem`, `clockFormat`, `accentPalette` and
/// `appearance` belong to `LocalizationManager` and `ThemeManager`, and onboarding writes them
/// through those managers, and only when the reader chose — see `CompleteOnboardingUseCase`.
nonisolated struct OnboardingRepository: OnboardingRepositoring {
    private let settingsStore: any SettingsStore

    init(settingsStore: any SettingsStore) {
        self.settingsStore = settingsStore
    }

    /// The stored version, or — for an install that finished the first onboarding before versions
    /// existed — 1, read from the legacy flag. Reading the flag here as well as migrating it means
    /// routing is right even on the launch that does the migration.
    var seenVersion: Int {
        if let version = settingsStore.double(for: .onboardingSeenVersion) {
            return max(Int(version), 0)
        }
        return settingsStore.bool(for: .onboardingCompleted) == true ? 1 : 0
    }

    // Both read through the shared accessors rather than decoding the keys here: the reminder
    // scheduler needs the same two pairs, and one decode with three readers is the whole point
    // of `SettingsStore+PrayerTimes`.
    var seededConfig: CalculationConfig? { settingsStore.storedCalculationConfig }

    var seededCoordinates: Coordinates? { settingsStore.storedCoordinates }

    var resumePageID: String? { settingsStore.string(for: .onboardingResumePage) }

    func saveResumePage(_ pageID: String) {
        settingsStore.set(pageID, for: .onboardingResumePage)
    }

    func migrateLegacyCompletionFlag() {
        guard settingsStore.double(for: .onboardingSeenVersion) == nil,
              settingsStore.bool(for: .onboardingCompleted) == true else { return }
        settingsStore.set(1.0, for: .onboardingSeenVersion)
    }

    func completeOnboarding(with seed: OnboardingSeed?, version: Int) {
        if let seed {
            settingsStore.set(seed.config.method.rawValue, for: .calculationMethod)
            settingsStore.set(seed.config.madhab.rawValue, for: .asrMadhab)

            if let coordinates = seed.coordinates {
                settingsStore.set(coordinates.latitude, for: .latitude)
                settingsStore.set(coordinates.longitude, for: .longitude)
            }
        }

        settingsStore.set(nil as String?, for: .onboardingResumePage)

        // Last, always. Everything above must already be readable by the time anything is
        // routed past the run.
        settingsStore.set(Double(version), for: .onboardingSeenVersion)
    }
}
