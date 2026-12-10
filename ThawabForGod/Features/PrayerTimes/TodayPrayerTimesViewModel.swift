//
//  TodayPrayerTimesViewModel.swift
//  ThawabForGod
//

import Foundation
import Observation

/// Today's schedule for the place shown on Home. The visible page follows Home's place and the
/// clock, including prayer arrivals and midnight in the place's time zone.
@Observable
@MainActor
final class TodayPrayerTimesViewModel {
    enum Phase: Equatable {
        case loading
        case ready(PrayerSchedule)
        case unavailable
    }

    private(set) var phase: Phase = .loading
    private(set) var day: Date
    private(set) var hijriDate: HijriDate
    private(set) var timeZone: TimeZone
    private(set) var placeName: String?
    /// The clock, moved every second. Only the live "in 1:23:45" label reads it — everything else
    /// on the page reads `upcomingPrayer` and `standing(of:)`, which move only when a prayer
    /// arrives, so a second's tick redraws one line rather than six rows.
    private(set) var now: Date
    /// The prayer the page is counting down to, as of the last tick.
    private(set) var upcomingPrayer: Prayer?
    /// Each prayer's dot. Stored, and reassigned only when a prayer arrives.
    private var standings: [Prayer: Standing] = [:]
    /// The current night before Fajr, then the displayed day's coming night.
    private(set) var night: NightTimes?
    var explaining: Prayer?

    /// Read through Home's observable state by the view, so a live fix can reload Today at once.
    var currentPlace: PrayerPlace { place() }
    var placeTimeCaptionName: String? { captionName() }
    var config: CalculationConfig { calculation.config }

    @ObservationIgnored private let useCase: GetPrayerScheduleUseCase
    @ObservationIgnored private let calculation: CalculationSettings
    @ObservationIgnored private let reminders: ReminderPreferences?
    @ObservationIgnored private let hijriDates: any HijriDateServicing
    @ObservationIgnored private let place: @MainActor () -> PrayerPlace
    @ObservationIgnored private let captionName: @MainActor () -> String?
    @ObservationIgnored private let clock: any ClockService
    /// The end of the displayed day — the place's next midnight — worked out once per load so the
    /// per-second tick is a comparison rather than a new calendar.
    @ObservationIgnored private var dayEnd: Date

    init(
        useCase: GetPrayerScheduleUseCase,
        calculation: CalculationSettings,
        reminders: ReminderPreferences? = nil,
        hijriDates: any HijriDateServicing,
        place: @escaping @MainActor () -> PrayerPlace,
        captionName: @escaping @MainActor () -> String? = { nil },
        clock: any ClockService = SystemClockService()
    ) {
        self.useCase = useCase
        self.calculation = calculation
        self.reminders = reminders
        self.hijriDates = hijriDates
        self.place = place
        self.captionName = captionName
        self.clock = clock

        let initialPlace = place()
        let instant = clock.now
        let today = Calendar.gregorian(in: initialPlace.timeZone).startOfDay(for: instant)
        day = today
        hijriDate = hijriDates.hijriComponents(for: today, in: initialPlace.timeZone)
        timeZone = initialPlace.timeZone
        placeName = initialPlace.name
        now = instant
        dayEnd = Calendar.gregorian(in: initialPlace.timeZone).endOfDay(containing: today)
    }

    enum Standing {
        case next
        case passed
        case upcoming
    }

    func standing(of time: PrayerTime) -> Standing {
        standings[time.prayer] ?? .upcoming
    }

    func remaining(until time: PrayerTime) -> TimeInterval? {
        let interval = time.date.timeIntervalSince(now)
        return interval > 0 ? interval : nil
    }

    func isReminding(_ prayer: Prayer) -> Bool? {
        guard let reminders, prayer.isObligatory else { return nil }
        return reminders.isEnabled(prayer)
    }

    /// The view's structured task owns this heartbeat; leaving the screen cancels it.
    func start() async {
        load()
        for await _ in clock.ticks(every: .seconds(1)) {
            tick()
        }
    }

    /// Rechecks the place's day even when the current schedule is unavailable.
    ///
    /// The place itself is not re-read here: it comes from settings and Home, and the view
    /// already reloads on `.onChange(of: currentPlace)`, so asking again every second would be
    /// the same answer at the cost of a settings read and a calendar.
    func tick() {
        let instant = clock.now
        guard instant >= day, instant < dayEnd else {
            load()
            return
        }
        if case .ready(let schedule) = phase, let fajr = schedule.time(for: .fajr),
           (now < fajr) != (instant < fajr) {
            load()
            return
        }
        now = instant
        updateStandings()
    }

    func load() {
        let currentPlace = place()
        let instant = clock.now
        let calendar = Calendar.gregorian(in: currentPlace.timeZone)
        let today = calendar.startOfDay(for: instant)
        now = instant
        day = today
        dayEnd = calendar.endOfDay(containing: today)
        hijriDate = hijriDates.hijriComponents(for: today, in: currentPlace.timeZone)
        timeZone = currentPlace.timeZone
        placeName = currentPlace.name
        defer { updateStandings() }
        do {
            let schedule = try useCase.schedule(
                for: currentPlace.coordinates,
                date: today,
                config: calculation.config,
                in: currentPlace.timeZone
            )
            if let fajr = schedule.time(for: .fajr), instant < fajr,
               let previousDay = calendar.date(byAdding: .day, value: -1, to: today) {
                night = (try? useCase.schedule(
                    for: currentPlace.coordinates,
                    date: previousDay,
                    config: calculation.config,
                    in: currentPlace.timeZone
                ))?.night
            } else {
                night = schedule.night
            }
            phase = .ready(schedule)
        } catch {
            phase = .unavailable
            night = nil
        }
    }

    /// Works out which prayer is next and which have passed, and writes them only when that has
    /// changed — an assignment is a redraw for whoever reads it, even of an equal value.
    private func updateStandings() {
        guard case .ready(let schedule) = phase else {
            if upcomingPrayer != nil { upcomingPrayer = nil }
            if !standings.isEmpty { standings = [:] }
            return
        }
        let upcoming = schedule.nextPrayer(at: now)?.prayer
        var current: [Prayer: Standing] = [:]
        for time in schedule.times {
            current[time.prayer] = upcoming == time.prayer ? .next : time.date <= now ? .passed : .upcoming
        }
        if upcoming != upcomingPrayer { upcomingPrayer = upcoming }
        if current != standings { standings = current }
    }
}
