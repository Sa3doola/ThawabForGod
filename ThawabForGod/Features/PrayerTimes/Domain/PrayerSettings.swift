//
//  PrayerSettings.swift
//  ThawabForGod
//

import Foundation

/// Everything the Prayer Settings sheet edits, as one value: where, how, and which reminders.
///
/// The sheet edits a **draft** of this and nothing else (PLAN §3.2). Done writes the difference
/// between the draft and the value the sheet opened with; dismissing drops the draft. That is
/// why it is a value and `Equatable`: "did anything change" is `draft != original`.
///
/// Every field is the **effective** value, what the app computes with, not what is stored: an
/// unset method reads as the region's recommendation and an unset reminder as on. The pickers draw
/// what is in force, and the repository writes back only the fields that moved, so a value
/// nobody touched stays unset.
///
/// In the app target rather than `Shared/` (a deviation from PLAN §3.1): no second process
/// edits prayer settings, and the reminder keys and their unset-means-on rule live app-side in
/// `Core/Notifications`.
nonisolated struct PrayerSettings: Equatable, Sendable {
    var location: PrayerLocation
    /// Method, madhab and the per-prayer corrections.
    var calculation: CalculationConfig
    /// The prayers whose reminders are on.
    var reminders: Set<Prayer>
}
