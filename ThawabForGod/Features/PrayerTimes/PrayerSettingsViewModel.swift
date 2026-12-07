//
//  PrayerSettingsViewModel.swift
//  ThawabForGod
//

import Foundation
import Observation

/// The Prayer Settings sheet's state: a **draft** of `PrayerSettings`, and the three ways out of
/// it (PLAN §3.2).
///
/// - **Done** writes the keys that changed and refreshes everything drawn from them. A sheet
///   closed with nothing changed writes nothing.
/// - **Restore** removes every prayer-settings key (D1). The sheet confirms first; that dialog is
///   the view's.
/// - **Dismiss** (a swipe, Cancel) drops the draft. Nothing reaches the store until Done.
///
/// Every edit goes to `draft` only. Permission prompts and "Open Settings" are not drafted: they
/// change system state, which the sheet cannot hold back, so the view performs them directly.
@Observable
@MainActor
final class PrayerSettingsViewModel {

    /// What the store held when the sheet opened. Done writes the difference from this.
    private(set) var original: PrayerSettings

    /// What the sheet is showing and editing.
    private(set) var draft: PrayerSettings

    /// Whether Done has anything to write.
    var hasChanges: Bool { draft != original }

    /// Today's times computed from the draft, for the sheet's preview row. `nil` where they cannot
    /// be computed (no position yet, or a polar day).
    var previewSchedule: PrayerSchedule? { todaysSchedule(draft) }

    @ObservationIgnored private let repository: any PrayerSettingsRepositoring
    @ObservationIgnored private let applier: ApplyPrayerSettingsUseCase
    @ObservationIgnored private let todaysSchedule: (PrayerSettings) -> PrayerSchedule?

    /// - Parameter todaysSchedule: today's times for a draft, built by the composition root
    ///   from the draft's place and calculation. Defaults to none, for tests that do not draw.
    init(
        repository: any PrayerSettingsRepositoring,
        apply: ApplyPrayerSettingsUseCase,
        todaysSchedule: @escaping (PrayerSettings) -> PrayerSchedule? = { _ in nil }
    ) {
        let current = repository.load()
        self.original = current
        self.draft = current
        self.repository = repository
        self.applier = apply
        self.todaysSchedule = todaysSchedule
    }

    /// Starts over from the store. Called as the sheet appears, so a sheet built earlier never
    /// edits values someone else has changed since.
    func open() {
        original = repository.load()
        draft = original
    }

    // MARK: Edits (draft only)

    func select(location: PrayerLocation) {
        draft.location = location
    }

    func select(method: PrayerCalculationMethod) {
        draft.calculation.method = method
    }

    func select(madhab: AsrMadhab) {
        draft.calculation.madhab = madhab
    }

    /// Clamped to ±30 by `PrayerTimeAdjustments`; Sunrise is ignored.
    func setAdjustment(_ minutes: Int, for prayer: Prayer) {
        draft.calculation.adjustments.set(minutes, for: prayer)
    }

    func setReminder(_ isOn: Bool, for prayer: Prayer) {
        guard prayer.isObligatory else { return }

        if isOn {
            draft.reminders.insert(prayer)
        } else {
            draft.reminders.remove(prayer)
        }
    }

    // MARK: The ways out

    /// Writes the draft's changes and refreshes. The view dismisses as soon as this is called;
    /// the write happens before the first suspension, so nothing reads the old values afterwards.
    func done() async {
        let draft = draft
        let original = original

        // From here on the sheet's baseline is what was written, so a second Done writes nothing.
        self.original = draft
        await applier.apply(draft, from: original)
    }

    /// Back to a fresh install's prayer settings (D1).
    func restore() async {
        await applier.restore()
        open()
    }

    /// Drops the draft. Writes nothing.
    func dismiss() {
        draft = original
    }
}
