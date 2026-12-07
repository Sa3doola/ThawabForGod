//
//  SettingsStorePrayerSettingsRepository.swift
//  ThawabForGod
//

import Foundation

/// `PrayerSettings` over the App Group `SettingsStore`: the same keys the widget, the reminders
/// and Home read, so a save is visible to all of them as soon as it returns.
nonisolated struct SettingsStorePrayerSettingsRepository: PrayerSettingsRepositoring {

    /// The keys Restore removes (D1). Public to the module so a test can hold the list to the
    /// decision rather than repeat it.
    static let restoredKeys: [SettingsKey] = [
        .calculationMethod, .asrMadhab,
        .adjustFajr, .adjustDhuhr, .adjustAsr, .adjustMaghrib, .adjustIsha,
        .reminderFajr, .reminderDhuhr, .reminderAsr, .reminderMaghrib, .reminderIsha,
        .locationMode, .manualLatitude, .manualLongitude, .manualName, .manualCityID, .manualTimeZone
    ]

    private let store: any SettingsStore
    private let locale: Locale

    /// - Parameter locale: decides the recommended method an unset choice reads as (D3).
    init(store: any SettingsStore, locale: Locale = .autoupdatingCurrent) {
        self.store = store
        self.locale = locale
    }

    func load() -> PrayerSettings {
        PrayerSettings(
            location: store.prayerLocation,
            calculation: store.effectiveCalculationConfig(locale: locale),
            reminders: store.enabledReminderPrayers
        )
    }

    func save(_ draft: PrayerSettings, from original: PrayerSettings) {
        if draft.location != original.location {
            // The whole place: the mode and the manual keys move together, and `.automatic`
            // removes them all rather than storing a default.
            store.store(draft.location)
        }

        let new = draft.calculation
        let old = original.calculation

        if new.method != old.method {
            store.set(new.method.rawValue, for: .calculationMethod)
        }
        if new.madhab != old.madhab {
            store.set(new.madhab.rawValue, for: .asrMadhab)
        }

        for prayer in PrayerTimeAdjustments.adjustable {
            let minutes = new.adjustments.minutes(for: prayer)
            guard minutes != old.adjustments.minutes(for: prayer),
                  let key = prayer.adjustmentSettingsKey else { continue }
            // Zero removes the key: a prayer back on its computed time has no choice to keep.
            store.set(minutes == 0 ? nil : Double(minutes), for: key)
        }

        for prayer in Prayer.remindable {
            let isOn = draft.reminders.contains(prayer)
            guard isOn != original.reminders.contains(prayer),
                  let key = prayer.reminderSettingsKey else { continue }
            store.set(isOn, for: key)
        }
    }

    func reset() {
        for key in Self.restoredKeys {
            // All three types. `UserDefaults` has one slot per key and removes it on the first,
            // but the protocol does not promise that: `InMemorySettingsStore` keeps a dictionary
            // per type, and a removal through the wrong one would leave the value standing.
            store.set(nil as String?, for: key)
            store.set(nil as Bool?, for: key)
            store.set(nil as Double?, for: key)
        }
    }
}
