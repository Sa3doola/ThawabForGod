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
    private(set) var now: Date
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
    @ObservationIgnored private var loadedPlace: PrayerPlace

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
        loadedPlace = initialPlace
    }

    var upcomingPrayer: Prayer? {
        guard case .ready(let schedule) = phase else { return nil }
        return schedule.nextPrayer(at: now)?.prayer
    }

    enum Standing {
        case next
        case passed
        case upcoming
    }

    func standing(of time: PrayerTime) -> Standing {
        if upcomingPrayer == time.prayer { return .next }
        return time.date <= now ? .passed : .upcoming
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

    /// Rechecks the place and its day even when the current schedule is unavailable.
    func tick() {
        let instant = clock.now
        let current = currentPlace
        let today = Calendar.gregorian(in: current.timeZone).startOfDay(for: instant)
        guard current == loadedPlace, today == day else {
            load()
            return
        }
        if case .ready(let schedule) = phase, let fajr = schedule.time(for: .fajr),
           (now < fajr) != (instant < fajr) {
            load()
            return
        }
        now = instant
    }

    func load() {
        let currentPlace = place()
        let instant = clock.now
        let today = Calendar.gregorian(in: currentPlace.timeZone).startOfDay(for: instant)
        now = instant
        loadedPlace = currentPlace
        day = today
        hijriDate = hijriDates.hijriComponents(for: today, in: currentPlace.timeZone)
        timeZone = currentPlace.timeZone
        placeName = currentPlace.name
        do {
            let schedule = try useCase.schedule(
                for: currentPlace.coordinates,
                date: today,
                config: calculation.config,
                in: currentPlace.timeZone
            )
            if let fajr = schedule.time(for: .fajr), instant < fajr,
               let previousDay = Calendar.gregorian(in: currentPlace.timeZone)
                .date(byAdding: .day, value: -1, to: today) {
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
}
