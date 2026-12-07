//
//  PrayerTimeRepositoring.swift
//  ThawabForGod
//

import Foundation

/// Where a day's prayer times come from.
///
/// Today the only source is on-device computation, so the implementation is a thin pass to
/// the engine. The protocol still earns its place: it is the seam use cases are tested
/// against, and it is where a cached or precomputed year would slot in without any caller
/// noticing.
nonisolated protocol PrayerTimeRepositoring: Sendable {
    /// The civil day `date` falls in, in the device's zone.
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig
    ) throws -> PrayerSchedule

    /// The civil day `date` falls in, in `timeZone`. See `PrayerTimeCalculating`.
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig,
        in timeZone: TimeZone
    ) throws -> PrayerSchedule
}

nonisolated extension PrayerTimeRepositoring {
    /// The device's zone, for a source that has no zone of its own: a test double that answers
    /// by day only needs to implement the zoned form.
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig
    ) throws -> PrayerSchedule {
        try schedule(for: coordinates, date: date, config: config, in: .autoupdatingCurrent)
    }
}
