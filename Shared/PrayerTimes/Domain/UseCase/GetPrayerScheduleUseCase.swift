//
//  GetPrayerScheduleUseCase.swift
//  ThawabForGod
//

import Foundation

/// Today's prayer times, and which one the app should be counting down to.
///
/// The second question is the reason this type exists. A `PrayerSchedule` can only answer it
/// within its own day, and the case that actually matters — the hours between Isha and the
/// following Fajr — needs a second day's times. That roll-over lives here, in a pure Swift
/// type with a mockable repository, so it can be tested without a clock or a view.
nonisolated struct GetPrayerScheduleUseCase: Sendable {
    private let repository: any PrayerTimeRepositoring
    private let calendar: Calendar

    /// - Parameter calendar: used only to step from one day to the next when no zone is named.
    ///   Injected so tests can pin a time zone rather than inherit the machine's. A caller
    ///   computing for a place passes the place's zone per call instead.
    init(repository: any PrayerTimeRepositoring, calendar: Calendar = .autoupdatingCurrent) {
        self.repository = repository
        self.calendar = calendar
    }

    /// The times for the civil day `date` falls in, as the repository counts days (the device's
    /// zone in the app).
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig
    ) throws -> PrayerSchedule {
        try day(for: coordinates, date: date, config: config, in: nil)
    }

    /// The times for the civil day `date` falls in **in `timeZone`**, the place's zone (PLAN D6).
    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig,
        in timeZone: TimeZone
    ) throws -> PrayerSchedule {
        try day(for: coordinates, date: date, config: config, in: timeZone)
    }

    /// The next marker after `now`, rolling into the following day's Fajr once Isha has passed.
    ///
    /// The three cases worth holding in mind: before Fajr the answer is today's Fajr; between
    /// two markers it is the later of the pair; after Isha it is tomorrow's Fajr, flagged.
    func upcomingPrayer(
        for coordinates: Coordinates,
        at now: Date,
        config: CalculationConfig
    ) throws -> UpcomingPrayer {
        try upcoming(for: coordinates, at: now, config: config, in: nil)
    }

    /// The same, with "today" and "tomorrow" counted in `timeZone`: the place's days.
    func upcomingPrayer(
        for coordinates: Coordinates,
        at now: Date,
        config: CalculationConfig,
        in timeZone: TimeZone
    ) throws -> UpcomingPrayer {
        try upcoming(for: coordinates, at: now, config: config, in: timeZone)
    }

    /// The last marker at or before `now`, reaching back into the previous day's Isha in the
    /// hours before Fajr.
    ///
    /// The mirror of `upcomingPrayer(for:at:config:)`, and it exists for one caller: the progress
    /// bar on the next-prayer card, which needs both ends of the window it is filling. Between
    /// Isha and Fajr the near end is a *different day's* Isha, and a bar anchored on today's
    /// would be drawn from a time that has not happened yet.
    func previousPrayer(
        for coordinates: Coordinates,
        at now: Date,
        config: CalculationConfig
    ) throws -> PassedPrayer {
        try previous(for: coordinates, at: now, config: config, in: nil)
    }

    /// The same, with "today" and "yesterday" counted in `timeZone`: the place's days.
    func previousPrayer(
        for coordinates: Coordinates,
        at now: Date,
        config: CalculationConfig,
        in timeZone: TimeZone
    ) throws -> PassedPrayer {
        try previous(for: coordinates, at: now, config: config, in: timeZone)
    }

    // MARK: One implementation for both

    // `nil` is "no zone named": the repository's own day and the injected calendar, exactly what
    // every caller got before a place had a zone. A zone is the place's, for both.

    private func day(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig,
        in timeZone: TimeZone?
    ) throws -> PrayerSchedule {
        guard let timeZone else {
            return try repository.schedule(for: coordinates, date: date, config: config)
        }
        return try repository.schedule(for: coordinates, date: date, config: config, in: timeZone)
    }

    private func stepper(in timeZone: TimeZone?) -> Calendar {
        timeZone.map(Calendar.gregorian(in:)) ?? calendar
    }

    private func upcoming(
        for coordinates: Coordinates,
        at now: Date,
        config: CalculationConfig,
        in timeZone: TimeZone?
    ) throws -> UpcomingPrayer {
        let today = try day(for: coordinates, date: now, config: config, in: timeZone)

        if let next = today.nextPrayer(at: now) {
            return UpcomingPrayer(time: next, isTomorrow: false)
        }

        guard let tomorrow = stepper(in: timeZone).date(byAdding: .day, value: 1, to: now) else {
            throw PrayerTimeError.invalidDate(now)
        }

        let tomorrowsTimes = try day(for: coordinates, date: tomorrow, config: config, in: timeZone)

        guard let fajr = tomorrowsTimes.time(for: .fajr) else {
            throw PrayerTimeError.notComputable(tomorrow)
        }

        return UpcomingPrayer(time: PrayerTime(prayer: .fajr, date: fajr), isTomorrow: true)
    }

    private func previous(
        for coordinates: Coordinates,
        at now: Date,
        config: CalculationConfig,
        in timeZone: TimeZone?
    ) throws -> PassedPrayer {
        let today = try day(for: coordinates, date: now, config: config, in: timeZone)

        if let previous = today.previousPrayer(at: now) {
            return PassedPrayer(time: previous, isYesterday: false)
        }

        guard let yesterday = stepper(in: timeZone).date(byAdding: .day, value: -1, to: now) else {
            throw PrayerTimeError.invalidDate(now)
        }

        let yesterdaysTimes = try day(for: coordinates, date: yesterday, config: config, in: timeZone)

        guard let isha = yesterdaysTimes.time(for: .isha) else {
            throw PrayerTimeError.notComputable(yesterday)
        }

        return PassedPrayer(time: PrayerTime(prayer: .isha, date: isha), isYesterday: true)
    }
}
