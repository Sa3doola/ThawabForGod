//
//  TodayPrayerTimesViewModelTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

@MainActor
struct TodayPrayerTimesViewModelTests {
    private let today = PrayerTimeFixtures.day(2026, 6, 15)

    private func makeViewModel(schedule: PrayerSchedule?) -> TodayPrayerTimesViewModel {
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 13))
        let repository = StubPrayerTimeRepository(
            schedules: schedule.map { [today: $0] } ?? [:]
        )
        return TodayPrayerTimesViewModel(
            useCase: GetPrayerScheduleUseCase(repository: repository, calendar: PrayerTimeFixtures.calendar),
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            hijriDates: StubHijriDateService(),
            place: {
                PrayerPlace(coordinates: .makkah, timeZone: .gmt, name: nil, isManual: false)
            },
            clock: clock
        )
    }

    @Test func computedDayShowsSixTimesAndNightDivisions() {
        let night = NightTimes(
            middleOfNight: PrayerTimeFixtures.instant(today, hour: 23),
            lastThirdOfNight: PrayerTimeFixtures.instant(today, hour: 25)
        )
        let schedule = PrayerSchedule(
            day: today,
            times: PrayerTimeFixtures.schedule(on: today).times,
            night: night
        )
        let viewModel = makeViewModel(schedule: schedule)

        viewModel.load()

        #expect(viewModel.day == today)
        #expect(viewModel.phase == .ready(schedule))
        #expect(viewModel.upcomingPrayer == .asr)
    }

    @Test func dayWithoutNightKeepsItsSixTimes() {
        let schedule = PrayerTimeFixtures.schedule(on: today)
        let viewModel = makeViewModel(schedule: schedule)

        viewModel.load()

        guard case .ready(let loaded) = viewModel.phase else {
            Issue.record("Expected the available day")
            return
        }
        #expect(loaded.times.count == 6)
        #expect(loaded.night == nil)
    }

    @Test func uncomputableDayIsUnavailable() {
        let viewModel = makeViewModel(schedule: nil)

        viewModel.load()

        #expect(viewModel.phase == .unavailable)
    }
}
