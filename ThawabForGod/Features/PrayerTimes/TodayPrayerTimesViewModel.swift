//
//  TodayPrayerTimesViewModel.swift
//  ThawabForGod
//

import Foundation
import Observation

/// Today's schedule for the place shown on Home. Recomputed on appearance so a changed place,
/// calculation method, or civil day reaches this screen when it opens.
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
    var explaining: Prayer?

    @ObservationIgnored private let useCase: GetPrayerScheduleUseCase
    @ObservationIgnored private let calculation: CalculationSettings
    @ObservationIgnored private let reminders: ReminderPreferences?
    @ObservationIgnored private let hijriDates: any HijriDateServicing
    @ObservationIgnored private let place: @MainActor () -> PrayerPlace
    @ObservationIgnored private let clock: any ClockService

    init(
        useCase: GetPrayerScheduleUseCase,
        calculation: CalculationSettings,
        reminders: ReminderPreferences? = nil,
        hijriDates: any HijriDateServicing,
        place: @escaping @MainActor () -> PrayerPlace,
        clock: any ClockService = SystemClockService()
    ) {
        self.useCase = useCase
        self.calculation = calculation
        self.reminders = reminders
        self.hijriDates = hijriDates
        self.place = place
        self.clock = clock

        let initialPlace = place()
        let today = Calendar.gregorian(in: initialPlace.timeZone).startOfDay(for: clock.now)
        day = today
        hijriDate = hijriDates.hijriComponents(for: today, in: initialPlace.timeZone)
        timeZone = initialPlace.timeZone
        placeName = initialPlace.name
    }

    var upcomingPrayer: Prayer? {
        guard case .ready(let schedule) = phase else { return nil }
        return schedule.nextPrayer(at: clock.now)?.prayer
    }

    enum Standing {
        case next
        case passed
        case upcoming
    }

    func standing(of time: PrayerTime) -> Standing {
        if upcomingPrayer == time.prayer { return .next }
        return time.date <= clock.now ? .passed : .upcoming
    }

    func remaining(until time: PrayerTime) -> TimeInterval? {
        let interval = time.date.timeIntervalSince(clock.now)
        return interval > 0 ? interval : nil
    }

    func isReminding(_ prayer: Prayer) -> Bool? {
        guard let reminders, prayer.isObligatory else { return nil }
        return reminders.isEnabled(prayer)
    }

    func load() {
        let currentPlace = place()
        let today = Calendar.gregorian(in: currentPlace.timeZone).startOfDay(for: clock.now)
        day = today
        hijriDate = hijriDates.hijriComponents(for: today, in: currentPlace.timeZone)
        timeZone = currentPlace.timeZone
        placeName = currentPlace.name
        do {
            phase = .ready(try useCase.schedule(
                for: currentPlace.coordinates,
                date: today,
                config: calculation.config,
                in: currentPlace.timeZone
            ))
        } catch {
            phase = .unavailable
        }
    }
}
