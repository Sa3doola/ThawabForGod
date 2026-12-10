//
//  TodayPrayerTimesViewModelTests.swift
//  ThawabForGodTests
//

import Foundation
import Observation
import os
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
        #expect(viewModel.night == night)
    }

    @Test func dayWithoutNightKeepsItsSixTimes() {
        let schedule = PrayerSchedule(
            day: today,
            times: PrayerTimeFixtures.schedule(on: today).times,
            night: nil
        )
        let viewModel = makeViewModel(schedule: schedule)

        viewModel.load()

        guard case .ready(let loaded) = viewModel.phase else {
            Issue.record("Expected the available day")
            return
        }
        #expect(loaded.times.count == 6)
        #expect(loaded.night == nil)
        #expect(viewModel.night == nil)
    }

    @Test func atTwoAMTodayShowsThePreviousDaysNight() {
        let yesterday = PrayerTimeFixtures.day(2026, 6, 14)
        let previousNight = NightTimes(
            middleOfNight: PrayerTimeFixtures.instant(today, hour: 0, minute: 30),
            lastThirdOfNight: PrayerTimeFixtures.instant(today, hour: 2)
        )
        let comingNight = NightTimes(
            middleOfNight: PrayerTimeFixtures.instant(today, hour: 24),
            lastThirdOfNight: PrayerTimeFixtures.instant(today, hour: 26)
        )
        let yesterdaySchedule = PrayerSchedule(
            day: yesterday,
            times: PrayerTimeFixtures.schedule(on: yesterday).times,
            night: previousNight
        )
        let todaySchedule = PrayerSchedule(
            day: today,
            times: PrayerTimeFixtures.schedule(on: today).times,
            night: comingNight
        )
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 2))
        let viewModel = makeViewModel(
            clock: clock,
            schedules: [yesterday: yesterdaySchedule, today: todaySchedule]
        )

        viewModel.load()
        #expect(viewModel.phase == .ready(todaySchedule))
        #expect(viewModel.night == previousNight)

        clock.move(to: PrayerTimeFixtures.instant(today, hour: 5))
        viewModel.tick()
        #expect(viewModel.night == comingNight)
    }

    @Test func uncomputableDayIsUnavailable() {
        let viewModel = makeViewModel(schedule: nil)

        viewModel.load()

        #expect(viewModel.phase == .unavailable)
    }

    @Test(.timeLimit(.minutes(1)))
    func theVisiblePageConsumesClockTicksUntilItLeaves() async throws {
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 13))
        let schedule = PrayerTimeFixtures.schedule(on: today)
        let viewModel = makeViewModel(clock: clock, schedules: [today: schedule])
        let asr = try #require(schedule.times.first { $0.prayer == .asr })
        let task = Task { await viewModel.start() }
        while !clock.isTicking { await Task.yield() }
        let before = try #require(viewModel.remaining(until: asr))

        clock.tick(after: 60)
        while viewModel.remaining(until: asr) == before { await Task.yield() }

        #expect(viewModel.remaining(until: asr) == before - 60)
        task.cancel()
        await task.value
        #expect(!clock.isTicking)
    }

    @Test func aTickUpdatesRemainingTimeAndTheNextPrayer() throws {
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 13))
        let schedule = PrayerTimeFixtures.schedule(on: today)
        let viewModel = makeViewModel(clock: clock, schedules: [today: schedule])
        viewModel.load()
        let asr = try #require(schedule.times.first { $0.prayer == .asr })
        let before = try #require(viewModel.remaining(until: asr))

        clock.advance(by: 60)
        viewModel.tick()
        #expect(viewModel.remaining(until: asr) == before - 60)

        clock.move(to: asr.date)
        viewModel.tick()
        #expect(viewModel.upcomingPrayer == .maghrib)
        #expect(viewModel.standing(of: asr) == .passed)
        #expect(viewModel.remaining(until: asr) == nil)
    }

    @Test func aTickAcrossPlaceMidnightLoadsTheNextDay() {
        let tomorrow = PrayerTimeFixtures.day(2026, 6, 16)
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 23, minute: 59))
        let viewModel = makeViewModel(
            clock: clock,
            schedules: [today: PrayerTimeFixtures.schedule(on: today),
                        tomorrow: PrayerTimeFixtures.schedule(on: tomorrow)]
        )
        viewModel.load()

        clock.move(to: PrayerTimeFixtures.instant(tomorrow, hour: 0, minute: 1))
        viewModel.tick()

        #expect(viewModel.day == tomorrow)
        #expect(viewModel.phase == .ready(PrayerTimeFixtures.schedule(on: tomorrow)))
    }

    /// A changed place reaches the page through `load()` — which the view calls from
    /// `.onChange(of: currentPlace)`, and the container after the settings sheet — not through
    /// the per-second tick, which no longer re-reads it.
    @Test func aChangedHomePlaceIsUsedOnTheNextLoad() throws {
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 13))
        let cairoZone = try #require(TimeZone(identifier: "Africa/Cairo"))
        let cairo = Coordinates(latitude: 30.0444, longitude: 31.2357)
        let box = PlaceBox(PrayerPlace(coordinates: .makkah, timeZone: .gmt, name: nil, isManual: false))
        let repository = RecordingPrayerTimeRepository(schedules: [today: PrayerTimeFixtures.schedule(on: today)])
        let viewModel = TodayPrayerTimesViewModel(
            useCase: GetPrayerScheduleUseCase(repository: repository, calendar: PrayerTimeFixtures.calendar),
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            hijriDates: StubHijriDateService(),
            place: { box.value },
            clock: clock
        )
        viewModel.load()

        box.value = PrayerPlace(coordinates: cairo, timeZone: cairoZone, name: "Cairo", isManual: true)
        viewModel.load()

        #expect(viewModel.currentPlace == box.value)
        #expect(viewModel.timeZone == cairoZone)
        #expect(viewModel.placeName == "Cairo")
        #expect(repository.requestedCoordinates == [.makkah, cairo])
        #expect(repository.requestedTimeZones == [.gmt, cairoZone])
    }

    /// The tick is a clock comparison: a second's beat must not ask for the place, which costs
    /// settings reads, nor touch a row's standing while no prayer has arrived.
    @Test func aTickReadsNeitherThePlaceNorTheStandingsBetweenPrayers() throws {
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 13))
        let schedule = PrayerTimeFixtures.schedule(on: today)
        let reads = PlaceReadCounter()
        let viewModel = TodayPrayerTimesViewModel(
            useCase: GetPrayerScheduleUseCase(
                repository: StubPrayerTimeRepository(schedules: [today: schedule]),
                calendar: PrayerTimeFixtures.calendar
            ),
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            hijriDates: StubHijriDateService(),
            place: {
                reads.count += 1
                return PrayerPlace(coordinates: .makkah, timeZone: .gmt, name: nil, isManual: false)
            },
            clock: clock
        )
        viewModel.load()
        let readsAfterLoad = reads.count
        let asr = try #require(schedule.times.first { $0.prayer == .asr })
        let dhuhr = try #require(schedule.times.first { $0.prayer == .dhuhr })

        let changed = ChangeFlag()
        withObservationTracking {
            _ = viewModel.standing(of: asr)
            _ = viewModel.upcomingPrayer
        } onChange: {
            changed.set()
        }
        for _ in 0..<5 {
            clock.advance(by: 1)
            viewModel.tick()
        }
        #expect(reads.count == readsAfterLoad)
        #expect(!changed.value)
        #expect(viewModel.standing(of: asr) == .next)
        #expect(viewModel.standing(of: dhuhr) == .passed)

        clock.move(to: asr.date)
        viewModel.tick()
        #expect(changed.value)
        #expect(viewModel.standing(of: asr) == .passed)
        #expect(viewModel.upcomingPrayer == .maghrib)
        #expect(reads.count == readsAfterLoad)
    }

    /// London is still on 15 June when Cairo has already started 16 June.
    @Test func cairoOnALondonClockUsesCairosCivilDayForAllThreeServices() throws {
        let londonZone = try #require(TimeZone(identifier: "Europe/London"))
        let cairoZone = try #require(TimeZone(identifier: "Africa/Cairo"))
        let cairo = Coordinates(latitude: 30.0444, longitude: 31.2357)
        let instant = PrayerTimeFixtures.instant(today, hour: 21, minute: 30)
        let cairoDay = Calendar.gregorian(in: cairoZone).startOfDay(for: instant)
        let schedule = PrayerSchedule(day: cairoDay, times: [])
        let repository = RecordingPrayerTimeRepository(schedules: [today: schedule])
        let hijri = ZoneRecordingHijriDates()
        let viewModel = TodayPrayerTimesViewModel(
            useCase: GetPrayerScheduleUseCase(repository: repository, calendar: .gregorian(in: londonZone)),
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            hijriDates: hijri,
            place: { PrayerPlace(coordinates: cairo, timeZone: cairoZone, name: "Cairo", isManual: true) },
            clock: TestClock(instant)
        )

        viewModel.load()

        #expect(Calendar.gregorian(in: londonZone).component(.day, from: instant) == 15)
        #expect(Calendar.gregorian(in: cairoZone).component(.day, from: viewModel.day) == 16)
        #expect(viewModel.day == cairoDay)
        #expect(viewModel.timeZone == cairoZone)
        #expect(viewModel.hijriDate == hijri.value)
        #expect(hijri.requestedTimeZones.last == cairoZone)
        #expect(repository.requestedTimeZones == [cairoZone])
        #expect(viewModel.phase == .ready(schedule))
    }

    private func makeViewModel(clock: TestClock, schedules: [Date: PrayerSchedule]) -> TodayPrayerTimesViewModel {
        TodayPrayerTimesViewModel(
            useCase: GetPrayerScheduleUseCase(
                repository: StubPrayerTimeRepository(schedules: schedules),
                calendar: PrayerTimeFixtures.calendar
            ),
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            hijriDates: StubHijriDateService(),
            place: { PrayerPlace(coordinates: .makkah, timeZone: .gmt, name: nil, isManual: false) },
            clock: clock
        )
    }
}

@MainActor
private final class PlaceReadCounter {
    var count = 0
}

/// Set from an observation's `onChange`, which is `@Sendable`; the lock is what makes that safe.
nonisolated private final class ChangeFlag: Sendable {
    private let lock = OSAllocatedUnfairLock(initialState: false)
    var value: Bool { lock.withLock { $0 } }
    func set() { lock.withLock { $0 = true } }
}

@MainActor
private final class PlaceBox {
    var value: PrayerPlace
    init(_ value: PrayerPlace) { self.value = value }
}

/// The protocol is nonisolated; every mutable read and write is protected by the lock.
nonisolated private final class ZoneRecordingHijriDates: HijriDateServicing, @unchecked Sendable {
    private let lock = NSLock()
    private var zones: [TimeZone] = []
    let value = HijriDate(day: 1, month: .muharram, year: 1448)

    var requestedTimeZones: [TimeZone] { lock.withLock { zones } }

    func hijriComponents(for date: Date, in timeZone: TimeZone) -> HijriDate {
        lock.withLock { zones.append(timeZone) }
        return value
    }

    func islamicEvents(on date: Date, in timeZone: TimeZone) -> [IslamicEvent] { [] }
}
