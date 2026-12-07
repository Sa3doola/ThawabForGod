//
//  PrayerSettingsRepositoring.swift
//  ThawabForGod
//

import Foundation

/// Reads and writes `PrayerSettings`, one key per choice.
///
/// Synchronous on purpose: the store is the App Group's `UserDefaults`, and PLAN §3.3 has the
/// write committed before anything is queued, so a widget or a refill that starts afterwards
/// cannot read the old values.
nonisolated protocol PrayerSettingsRepositoring: Sendable {
    /// The settings in force: stored choices, with each unset one resolved to its default.
    func load() -> PrayerSettings

    /// Writes the keys of the fields that differ between `draft` and `original`, and **only**
    /// those. A field the reader left alone is not written, so an unset key stays unset, which is
    /// the project's rule about preferences.
    func save(_ draft: PrayerSettings, from original: PrayerSettings)

    /// Removes every prayer-settings key (D1): method, madhab, the five corrections, the five
    /// reminders, the location mode and the manual place. Onboarding's `latitude`/`longitude` and
    /// the last-known cache are not prayer settings and stay.
    func reset()
}
