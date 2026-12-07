//
//  PrayerTimeCalculating.swift
//  ThawabForGod
//

import Foundation

/// The prayer-times engine, as the rest of the app sees it.
///
/// One protocol covers both features that need the same astronomy: today's times, and the
/// Qibla bearing. Keeping them together is what stops the Qibla slice from growing a second,
/// subtly different copy of the maths.
///
/// Synchronous by design. This is arithmetic over a handful of angles — there is nothing to
/// await, and making it `async` would only add ceremony. `nonisolated` so a caller off the
/// main actor (a notification scheduler, say) can use it directly.
nonisolated protocol PrayerTimeCalculating: Sendable {
    /// The times for the civil day that `date` falls in, in the calculator's own zone (the
    /// device's unless it was built for another).
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig
    ) throws -> PrayerSchedule

    /// The times for the civil day that `date` falls in **in `timeZone`**: the place's zone,
    /// which for a city picked on the other side of the world is not the device's (PLAN D6).
    ///
    /// The zone decides only *which day* is computed. The instants that come back are absolute,
    /// so a reminder built from them fires at the same moment whatever zone the device is in.
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig,
        in timeZone: TimeZone
    ) throws -> PrayerSchedule

    /// The heading to the Kaaba from `coordinates`, in degrees clockwise from true north.
    func qiblaBearing(from coordinates: Coordinates) -> Double
}

nonisolated extension PrayerTimeCalculating {
    /// The device's zone, for a calculator with no zone of its own. `PrayerTimeEngine` replaces
    /// this with the zone it was built for.
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig
    ) throws -> PrayerSchedule {
        try schedule(for: coordinates, date: date, config: config, in: .autoupdatingCurrent)
    }
}
