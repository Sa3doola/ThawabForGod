//
//  NextPrayerState.swift
//  ThawabForGod
//

import Foundation

/// Everything the next-prayer card draws, except the part that changes every second.
///
/// The countdown is deliberately *not* in here. Observation tracks reads per property, so a value
/// that ticks once a second belongs on its own property — folding it into this one would
/// invalidate the whole card, six prayer entries and all, sixty times a minute. What lives here
/// is what changes when a *prayer* changes, which is a few times a day.
///
/// It is a Domain value rather than a view-model nested type so the card's rules — which entry is
/// next, which have passed, how full the bar is — can be tested without a view or a clock.
nonisolated struct NextPrayerState: Equatable, Sendable {

    /// The day the entries below belong to.
    let schedule: PrayerSchedule

    /// The marker whose window we are inside, or `nil` before the day's Fajr.
    let currentPrayer: Prayer?

    /// What the countdown is running towards, which after Isha is tomorrow's Fajr.
    let upcoming: UpcomingPrayer

    /// The near end of the window the progress bar fills, if it could be resolved.
    ///
    /// Optional because it must never be able to take the card down with it: it is decoration,
    /// and the hours before Fajr need a *second* day's times to anchor it, which is one more
    /// thing that can fail than the card itself needs.
    let previous: PassedPrayer?

    /// Whose clock the times are read on: the place's (PLAN D6), the device's for an automatic
    /// place. Carried with the times so a view that draws one cannot draw it on the wrong clock.
    let timeZone: TimeZone

    /// The day the hero's six markers draw: `schedule`, except after Isha (redesign P1).
    ///
    /// From Isha until the place's midnight the countdown is for the next civil day's Fajr, and a
    /// strip of today's six — every one of them behind us — under it is a widget lying about the
    /// day. So the strip turns over with the countdown and shows the **next** day's six, with its
    /// Fajr as the next marker: the widget's rule (`NextPrayerTimeline`). At midnight the schedule
    /// itself rolls over to that same day, so nothing visibly changes. The night's two divisions
    /// stay on `schedule` throughout — the coming night is tonight's, whichever day the strip shows.
    ///
    /// `schedule` again when the next day's six could not all be computed (a polar day), which is
    /// how the strip has always looked after Isha: today's six, nothing picked out.
    let stripSchedule: PrayerSchedule

    init(
        schedule: PrayerSchedule,
        currentPrayer: Prayer?,
        upcoming: UpcomingPrayer,
        previous: PassedPrayer?,
        timeZone: TimeZone = .autoupdatingCurrent,
        stripSchedule: PrayerSchedule? = nil
    ) {
        self.schedule = schedule
        self.currentPrayer = currentPrayer
        self.upcoming = upcoming
        self.previous = previous
        self.timeZone = timeZone
        self.stripSchedule = stripSchedule ?? schedule
    }

    // MARK: The day's entries

    /// The six markers, in order.
    var times: [PrayerTime] { schedule.times }

    func isCurrent(_ prayer: Prayer) -> Bool {
        currentPrayer == prayer
    }

    /// Whether this entry is the one being counted down to.
    ///
    /// The `isTomorrow` guard is the whole point: after Isha the countdown targets the *next*
    /// day's Fajr, and wrapping today's Fajr entry in the highlight capsule would say the day is
    /// about to start rather than about to end.
    func isUpcoming(_ prayer: Prayer) -> Bool {
        !upcoming.isTomorrow && upcoming.prayer == prayer
    }

    /// Whether this entry is behind us, and should be drawn dimmed.
    ///
    /// Answered from `currentPrayer` rather than from a clock: the current marker is by
    /// definition the last one that has passed, so everything up to and including it is done and
    /// everything after it is not. That keeps the whole type free of `now`, which is what lets it
    /// be tested without one.
    func hasPassed(_ prayer: Prayer) -> Bool {
        guard let currentPrayer,
              let current = times.firstIndex(where: { $0.prayer == currentPrayer }),
              let subject = times.firstIndex(where: { $0.prayer == prayer }) else {
            // Before Fajr nothing today has passed yet.
            return false
        }

        return subject <= current
    }

    // MARK: The strip

    /// How one of the strip's markers is drawn.
    enum DayMarker: Equatable, Sendable {
        /// The one being counted down to: a filled tile.
        case next
        /// The one whose window is open: a tinted tile.
        case current
        /// Behind us: dimmed.
        case passed
        /// Still to come.
        case ahead
    }

    /// The six markers the strip draws, in order.
    var stripTimes: [PrayerTime] { stripSchedule.times }

    /// Whether the strip has turned over to the next day's six (after Isha).
    var stripShowsNextDay: Bool { stripSchedule.day != schedule.day }

    /// How the strip draws `prayer`.
    ///
    /// On the next day's six only the countdown's own Fajr is picked out — nothing in a day that
    /// has not started is current or behind us. On today's six: the next marker, then the open
    /// window, then what has passed.
    ///
    /// **After Isha with no next day to show** (a polar next day, PLAN §3.8) the strip is today's
    /// six with **nothing filled**: every one of them is behind us, the countdown is for a Fajr
    /// that is not on the strip, and a tinted "current" Isha would claim a window the countdown
    /// has already left (REVIEW-R2 finding 2). So all six are dimmed, which is how the strip has
    /// always looked after Isha.
    func stripMarker(for prayer: Prayer) -> DayMarker {
        if stripShowsNextDay {
            return upcoming.isTomorrow && upcoming.prayer == prayer ? .next : .ahead
        }
        if upcoming.isTomorrow { return .passed }
        if isUpcoming(prayer) { return .next }
        if isCurrent(prayer) { return .current }
        if hasPassed(prayer) { return .passed }
        return .ahead
    }

    // MARK: The progress bar

    /// How long the window between the last marker and the next one is, or `nil` when the near
    /// end could not be resolved.
    var windowDuration: TimeInterval? {
        guard let previous else { return nil }

        let duration = upcoming.date.timeIntervalSince(previous.date)
        // Zero would divide, and negative would mean the two ends arrived out of order — which
        // can only happen if the schedules they came from disagree.
        return duration > 0 ? duration : nil
    }

    /// How much of the current window has elapsed, from the seconds still to go.
    ///
    /// Takes the remaining time rather than reading a clock so that the bar and the countdown are
    /// always drawn from the same instant — two independent reads of `Date()` one line apart can
    /// straddle a second and leave the two disagreeing.
    func progress(remaining: TimeInterval) -> Double {
        guard let windowDuration else { return 0 }

        return min(max(1 - (remaining / windowDuration), 0), 1)
    }
}
