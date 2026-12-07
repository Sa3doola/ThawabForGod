//
//  PrayerTimesRefreshing.swift
//  ThawabForGod
//

import Foundation

/// Brings everything computed from the prayer settings up to date: the pending reminders, the
/// widget timelines and, on iOS, the next background top-up (PLAN §3.3, steps 4–6).
///
/// A protocol so the apply use case can be tested with a spy. `PrayerTimesRefresher`, in the
/// composition root, is the one implementation.
@MainActor
protocol PrayerTimesRefreshing: AnyObject {
    /// Asks for a run and returns once a run that **started after this call** has finished, so the
    /// caller knows that run read the values committed before the call.
    func refresh() async
}
