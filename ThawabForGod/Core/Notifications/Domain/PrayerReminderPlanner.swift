//
//  PrayerReminderPlanner.swift
//  ThawabForGod
//

import Foundation

/// Works out which reminders should be pending right now.
///
/// **The whole reason this is a separate type**: iOS keeps at most 64 pending local
/// notifications per app and silently drops the rest, so "schedule a year of prayer times" is
/// not an option. What the app can do instead is keep a short rolling window filled and refill
/// it whenever it is opened — which turns the problem into an arithmetic one, and arithmetic
/// belongs in Domain where it can be tested without a notification centre.
///
/// Pure and `nonisolated`: it computes times through `PrayerTimeRepositoring`, which is the same
/// seam Home reads through, so reminders and the screen can never disagree about when Asr is.
nonisolated struct PrayerReminderPlanner: Sendable {

    /// How many days ahead to fill.
    ///
    /// Seven days × five obligatory prayers = thirty-five requests, plus the window-ending notice:
    /// thirty-six of the system's sixty-four (PLAN D2). A week rather than as many days as fit,
    /// because the window is refilled every time the app opens and by a daily background task, so
    /// a longer one buys little; and the headroom absorbs a future feature that wants a few
    /// notifications of its own without anyone having to rediscover the cap.
    static let windowDays = 7

    /// The system's hard limit. Not a target — a ceiling the plan is clamped to, so a bad
    /// window length can only ever schedule fewer reminders, never lose them at random.
    static let systemPendingLimit = 64

    /// The most reminders a plan may hold: the system's limit, less the slot the window-ending
    /// notice needs.
    static let reminderLimit = systemPendingLimit - 1

    /// How long after the last planned reminder the window-ending notice fires.
    ///
    /// Long enough that it never competes with that reminder on the lock screen, short enough
    /// that a reader whose reminders are about to stop hears about it the same evening.
    static let windowEndDelay: TimeInterval = 30 * 60

    /// When the window-ending notice ("Prayer reminders paused") should fire for `reminders`, or
    /// `nil` when nothing is planned and so nothing can stop (PLAN §3.4).
    ///
    /// **This is the answer to a platform limit, not a feature.** iOS may never run the background
    /// refill (Background App Refresh off, Low Power Mode, a force-quit app), so a window that is
    /// never refilled simply runs out and the reader is left wondering why the reminders stopped.
    /// The notice is the last request in every plan; each refill replaces it with one further out,
    /// so a reader who opens the app, or gets a background run, never sees it.
    static func windowEnd(after reminders: [PrayerReminder]) -> Date? {
        reminders.map(\.date).max().map { $0.addingTimeInterval(windowEndDelay) }
    }

    private let repository: any PrayerTimeRepositoring
    private let windowDays: Int

    /// Gregorian and in the user's zone, for the same two reasons `PrayerTimeEngine` builds its
    /// own: day arithmetic must not run in Hijri on a device set to the Islamic calendar, and
    /// the zone decides which civil day an instant belongs to.
    private let calendar: Calendar

    init(
        repository: any PrayerTimeRepositoring,
        windowDays: Int = PrayerReminderPlanner.windowDays,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.repository = repository
        self.windowDays = windowDays

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    /// The reminders that should be pending, in chronological order.
    ///
    /// - Parameters:
    ///   - now: everything at or before this instant is left out — today's Fajr is history by
    ///     the afternoon, and scheduling it would either fire immediately or not at all.
    ///   - enabled: the prayers the user wants reminding of. Non-obligatory markers are dropped
    ///     whatever this says: sunrise ends Fajr's window rather than starting a prayer.
    func reminders(
        from now: Date,
        coordinates: Coordinates,
        config: CalculationConfig,
        enabled: Set<Prayer>
    ) -> [PrayerReminder] {
        reminders(from: now, coordinates: coordinates, config: config, enabled: enabled, zone: nil)
    }

    /// The same, for a place in `timeZone` (PLAN D6): the window is the place's next days, each
    /// reminder's identifier names the place's civil day, and its time is stated on the place's
    /// clock. The instants are the place's prayer times whatever zone the device is in.
    func reminders(
        from now: Date,
        coordinates: Coordinates,
        config: CalculationConfig,
        enabled: Set<Prayer>,
        in timeZone: TimeZone
    ) -> [PrayerReminder] {
        reminders(from: now, coordinates: coordinates, config: config, enabled: enabled, zone: timeZone)
    }

    /// `zone == nil` is the planner's own calendar and the repository's own day: what every
    /// refresh did before a place had a zone.
    private func reminders(
        from now: Date,
        coordinates: Coordinates,
        config: CalculationConfig,
        enabled: Set<Prayer>,
        zone: TimeZone?
    ) -> [PrayerReminder] {
        let wanted = enabled.filter(\.isObligatory)
        guard !wanted.isEmpty, windowDays > 0 else { return [] }

        let calendar = zone.map(Calendar.gregorian(in:)) ?? calendar
        let today = calendar.startOfDay(for: now)
        var reminders: [PrayerReminder] = []

        for offset in 0..<windowDays {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  // A day that cannot be computed is skipped rather than fatal: inside the
                  // polar circles some days genuinely have no Fajr, and the rest of the window
                  // is still worth scheduling.
                  let schedule = try? daySchedule(for: coordinates, date: day, config: config, zone: zone) else {
                continue
            }

            let dayComponents = calendar.dateComponents([.year, .month, .day], from: schedule.day)

            for time in schedule.times where wanted.contains(time.prayer) && time.date > now {
                guard let id = ReminderIdentifier.make(day: dayComponents, prayer: time.prayer) else {
                    continue
                }
                reminders.append(
                    PrayerReminder(prayer: time.prayer, date: time.date, id: id, timeZone: zone)
                )
            }
        }

        // Sorted before clamping, so if the ceiling is ever reached it is the furthest-out
        // reminders that are dropped — the ones a later refresh will schedule anyway.
        return Array(reminders.sorted { $0.date < $1.date }.prefix(Self.reminderLimit))
    }

    private func daySchedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig,
        zone: TimeZone?
    ) throws -> PrayerSchedule {
        guard let zone else {
            return try repository.schedule(for: coordinates, date: date, config: config)
        }
        return try repository.schedule(for: coordinates, date: date, config: config, in: zone)
    }
}
