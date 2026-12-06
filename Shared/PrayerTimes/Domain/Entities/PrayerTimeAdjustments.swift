//
//  PrayerTimeAdjustments.swift
//  ThawabForGod
//

import Foundation

/// The reader's own correction to each prayer's computed time, in whole minutes.
///
/// It exists because a calculated time and the time a local mosque calls the adhan are often a
/// few minutes apart: many timetables add a margin of caution (*ihtiyat*) on top of the
/// astronomy. This is how a reader makes the app agree with the timetable they actually pray by.
///
/// **The five obligatory prayers only.** Sunrise is a marker, the end of Fajr's window, not a
/// prayer, and the requirement is a correction per prayer.
///
/// **Clamped to ±30 minutes.** Real corrections are a few minutes; thirty leaves headroom without
/// letting a stray value push one prayer past its neighbour. The shortest gap between adjacent
/// prayers under any supported method is well over an hour outside the polar days, so two
/// corrections at opposite ends of the range still cannot reorder the day.
///
/// Stored sparsely: a prayer at zero has no entry, so two values that adjust nothing compare
/// equal however they were built.
nonisolated struct PrayerTimeAdjustments: Hashable, Sendable {

    /// The range a correction is clamped to, in minutes.
    static let range = -30...30

    /// The prayers that can be corrected, in the day's order.
    static let adjustable: [Prayer] = Prayer.allCases.filter(\.isObligatory)

    /// No corrections at all.
    static let zero = PrayerTimeAdjustments()

    private var storage: [Prayer: Int]

    /// - Parameter minutes: values outside `range` are clamped; Sunrise and zeros are dropped.
    init(_ minutes: [Prayer: Int] = [:]) {
        storage = [:]
        for (prayer, value) in minutes {
            set(value, for: prayer)
        }
    }

    /// The correction for `prayer`, in minutes. Zero for Sunrise and for anything not corrected.
    func minutes(for prayer: Prayer) -> Int {
        storage[prayer] ?? 0
    }

    /// Sets the correction for `prayer`, clamped to `range`. Ignored for Sunrise.
    mutating func set(_ minutes: Int, for prayer: Prayer) {
        guard prayer.isObligatory else { return }

        let clamped = Self.clamp(minutes)
        storage[prayer] = clamped == 0 ? nil : clamped
    }

    /// Whether every prayer is at its computed time.
    var isZero: Bool { storage.isEmpty }

    static func clamp(_ minutes: Int) -> Int {
        min(max(minutes, range.lowerBound), range.upperBound)
    }
}
