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
/// - **Restore** removes every prayer-settings key (D1), after confirmation.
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

    /// The sheet binds its confirmation dialog to this state.
    var isConfirmingRestore = false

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
        isConfirmingRestore = false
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

    /// Commits before returning, then starts the slow reminder/widget refresh independently of
    /// the sheet. `nil` means there was no edit and no refresh to do.
    @discardableResult
    func requestDone() -> Task<Void, Never>? {
        guard hasChanges else { return nil }
        let selected = draft
        let previous = original
        guard applier.commit(selected, from: previous) else { return nil }
        original = selected
        return Task { await applier.refresh() }
    }

    func requestRestore() {
        isConfirmingRestore = true
    }

    /// Called only by the dialog's destructive action. A cancelled dialog changes nothing.
    @discardableResult
    func confirmRestore() -> Task<Void, Never> {
        isConfirmingRestore = false
        applier.commitRestore()
        open()
        return Task { await applier.refresh() }
    }

    /// Awaitable form for callers that need the refresh to finish, such as integration tests.
    /// The sheet uses `requestDone()` to close as soon as the synchronous commit completes.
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
        isConfirmingRestore = false
    }
}
