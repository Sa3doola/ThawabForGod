//
//  HijriDateServicing.swift
//  ThawabForGod
//

import Foundation

/// Converts an instant to its Hijri date, and answers what falls on it.
///
/// `nonisolated` and `Sendable`: this is pure value logic over a calendar table with no state
/// to protect, so it runs wherever the caller already is — the view model calls it
/// synchronously on the main actor, and a future notification scheduler can call it from a
/// background task without an actor hop.
nonisolated protocol HijriDateServicing: Sendable {
    /// The Hijri date of the civil day `date` falls in, in the service's own zone.
    func hijriComponents(for date: Date) -> HijriDate

    /// The same in `timeZone`: the place's, for a city whose civil day is not the device's
    /// (PLAN D6). At 23:00 in London it is already the next day in Cairo, and so the next Hijri
    /// date there too.
    func hijriComponents(for date: Date, in timeZone: TimeZone) -> HijriDate

    /// Every event sharing the given date's Hijri day and month. Empty on most days.
    func islamicEvents(on date: Date) -> [IslamicEvent]

    /// The same, for the Hijri date in `timeZone`.
    func islamicEvents(on date: Date, in timeZone: TimeZone) -> [IslamicEvent]
}

nonisolated extension HijriDateServicing {
    /// The device's zone, for a service with no zone of its own. `HijriDateService` replaces
    /// both with the zone it was built for.
    func hijriComponents(for date: Date) -> HijriDate {
        hijriComponents(for: date, in: .autoupdatingCurrent)
    }

    func islamicEvents(on date: Date) -> [IslamicEvent] {
        islamicEvents(on: date, in: .autoupdatingCurrent)
    }
}
