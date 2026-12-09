//
//  PrayerWidgetKind.swift
//  ThawabForGod
//

import Foundation

/// The `kind` strings of the widgets drawn from the prayer schedule.
///
/// Here rather than as literals in each `Widget` so the app can name them: when only the schedule
/// changed — the place, the method, the toggles — `PrayerTimesRefresher` reloads these and leaves
/// the Quran's two kinds and the Hijri date, which read none of it, alone. **The values are
/// fixed**: an installed widget is bound to its kind, and renaming one blanks every copy on every
/// Home Screen.
nonisolated enum PrayerWidgetKind {
    static let nextPrayer = "NextPrayerWidget"
    static let countdown = "PrayerCountdownWidget"
    static let allPrayers = "AllPrayersWidget"

    /// A new kind drawn from the prayer schedule goes here too, or a schedule change will not
    /// reach it until its own timeline runs out.
    static let all = [nextPrayer, countdown, allPrayers]
}
