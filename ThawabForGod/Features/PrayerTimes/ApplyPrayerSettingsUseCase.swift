//
//  ApplyPrayerSettingsUseCase.swift
//  ThawabForGod
//

import Foundation

/// Applies a Prayer Settings draft, or a Restore, in PLAN §3.3's order:
///
/// 1. write the changed keys (synchronous, the App Group store);
/// 2. bring the in-memory mirrors (`CalculationSettings`, `ReminderPreferences`) up to the store;
/// 3. reload the screens drawn from them (Home, and the Mac's menu bar);
/// 4–6. ask the refresher for the reminders, the widgets and the next background top-up.
///
/// 1–3 run on the main actor **before anything is awaited**, so every value is committed before
/// a refresh is queued and the refresh, whenever it runs, reads the new values. That ordering is
/// the reason this is one use case rather than four calls at the sheet's call site.
@MainActor
struct ApplyPrayerSettingsUseCase {
    private let repository: any PrayerSettingsRepositoring
    private let calculation: CalculationSettings
    private let reminders: ReminderPreferences
    private let reloadScreens: () -> Void
    private let refresher: any PrayerTimesRefreshing

    /// - Parameter reloadScreens: step 3, assembled by the composition root, which is the only
    ///   layer that knows which screens are alive.
    init(
        repository: any PrayerSettingsRepositoring,
        calculation: CalculationSettings,
        reminders: ReminderPreferences,
        reloadScreens: @escaping () -> Void,
        refresher: any PrayerTimesRefreshing
    ) {
        self.repository = repository
        self.calculation = calculation
        self.reminders = reminders
        self.reloadScreens = reloadScreens
        self.refresher = refresher
    }

    /// Writes what differs between `draft` and `original`, then refreshes. Nothing at all when
    /// they are equal: no key, no reload, no refill.
    func apply(_ draft: PrayerSettings, from original: PrayerSettings) async {
        guard commit(draft, from: original) else { return }
        await refresh()
    }

    /// Removes every prayer-settings key (D1), then refreshes. The result is a fresh install's:
    /// automatic location, the region's method, Shafi, no corrections, every reminder on.
    func restore() async {
        commitRestore()
        await refresh()
    }

    /// Steps 1–3, before the sheet closes or a background refresh is started.
    @discardableResult
    func commit(_ draft: PrayerSettings, from original: PrayerSettings) -> Bool {
        guard draft != original else { return false }
        repository.save(draft, from: original)
        propagate()
        return true
    }

    /// Restore's reset and screen updates, likewise synchronous.
    func commitRestore() {
        repository.reset()
        propagate()
    }

    /// Steps 4–6 may finish after the sheet has dismissed.
    func refresh() async {
        await refresher.refresh()
    }

    private func propagate() {
        calculation.reload()
        reminders.reload()
        reloadScreens()
    }
}
