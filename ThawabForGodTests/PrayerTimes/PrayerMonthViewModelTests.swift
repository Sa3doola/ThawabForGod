import Foundation
import Testing
@testable import ThawabForGod

@MainActor
struct PrayerMonthViewModelTests {
    private let cairo = TimeZone(identifier: "Africa/Cairo")!
    private let london = TimeZone(identifier: "Europe/London")!

    private func model(
        place: @escaping @MainActor () -> PrayerPlace,
        calculation: CalculationSettings,
        repository: any PrayerTimeRepositoring,
        clock: any ClockService
    ) -> PrayerMonthViewModel {
        PrayerMonthViewModel(
            makeUseCase: { zone in
                GetPrayerMonthUseCase(
                    repository: repository,
                    hijriCalendar: HijriCalendarService(timeZone: zone),
                    hijriDates: HijriDateService(timeZone: zone, events: []),
                    timeZone: zone
                )
            },
            calculation: calculation,
            place: place,
            clock: clock
        )
    }

    private func place(_ zone: TimeZone) -> PrayerPlace {
        PrayerPlace(coordinates: .makkah, timeZone: zone, name: nil, isManual: true)
    }

    @Test func initialMonthHasOneRowPerDayAndTodayInPlaceZone() throws {
        let store = InMemorySettingsStore()
        let clock = TestClock(PrayerTimeFixtures.instant(PrayerTimeFixtures.day(2026, 7, 1), hour: 22))
        let model = model(
            place: { place(cairo) },
            calculation: CalculationSettings(config: .default, settingsStore: store),
            repository: StubPrayerTimeRepository(),
            clock: clock
        )
        model.load()
        let month = try #require(model.month)
        #expect(month.kind.calendar == .hijri)
        #expect(month.days.count == 29 || month.days.count == 30)
        #expect(month.days.filter(model.isToday).count == 1)
        #expect(Calendar.gregorian(in: cairo).component(.day, from: model.today) == 2)
        #expect(month.days.allSatisfy { $0.schedule == nil })
    }

    @Test func navigationAndToggleUseTodayThenFirstDay() throws {
        let store = InMemorySettingsStore()
        let clock = TestClock(PrayerTimeFixtures.day(2026, 7, 15))
        let model = model(
            place: { place(cairo) },
            calculation: CalculationSettings(config: .default, settingsStore: store),
            repository: StubPrayerTimeRepository(), clock: clock
        )
        model.load()
        model.toggleCalendar()
        #expect(model.kind == .gregorian(GregorianMonthKey(year: 2026, month: 7)))
        model.goNext()
        #expect(model.kind == .gregorian(GregorianMonthKey(year: 2026, month: 8)))
        let first = try #require(model.month?.days.first?.date)
        model.toggleCalendar()
        let expected = HijriCalendarService(timeZone: cairo).monthKey(containing: first)
        #expect(model.kind == .hijri(expected))
    }

    @Test func placeAndSettingsReloadRecomputeRows() throws {
        let store = InMemorySettingsStore()
        let calculation = CalculationSettings(config: .default, settingsStore: store)
        let repository = RecordingPrayerTimeRepository(schedules: [:])
        let clock = TestClock(PrayerTimeFixtures.day(2026, 7, 15))
        var selected = place(cairo)
        let model = model(place: { selected }, calculation: calculation, repository: repository, clock: clock)
        model.load()
        #expect(repository.requestedTimeZones.allSatisfy { $0 == cairo })

        selected = place(london)
        store.set(PrayerCalculationMethod.egyptian.rawValue, for: .calculationMethod)
        calculation.reload()
        model.load()
        #expect(model.timeZone == london)
        #expect(repository.requestedTimeZones.last == london)
        #expect(repository.requestedConfigs.last == calculation.config)
        #expect(model.month?.days.count == 29 || model.month?.days.count == 30)
    }

    @Test func navigationStopsAtSupportedEdges() {
        let store = InMemorySettingsStore()
        let calculation = CalculationSettings(config: .default, settingsStore: store)
        let first = model(
            place: { place(cairo) }, calculation: calculation,
            repository: StubPrayerTimeRepository(),
            clock: TestClock(PrayerTimeFixtures.day(1900, 5, 1))
        )
        first.load()
        #expect(first.previous == nil)

        let last = model(
            place: { place(cairo) }, calculation: calculation,
            repository: StubPrayerTimeRepository(),
            clock: TestClock(PrayerTimeFixtures.day(2077, 11, 15))
        )
        last.load()
        #expect(last.next == nil)
    }

    @Test func reopeningNextMonthCreatesATodayMonthModel() throws {
        let store = InMemorySettingsStore()
        let calculation = CalculationSettings(config: .default, settingsStore: store)
        let clock = TestClock(PrayerTimeFixtures.day(2026, 7, 15))
        let makeModel = {
            self.model(place: { self.place(self.cairo) }, calculation: calculation,
                       repository: StubPrayerTimeRepository(), clock: clock)
        }
        let firstOpen = makeModel()
        firstOpen.load()
        guard case .hijri(let key) = firstOpen.kind else {
            Issue.record("Expected the initial Hijri month")
            return
        }
        firstOpen.goNext()
        let nextDay = try #require(HijriCalendarService(timeZone: cairo)
            .monthGrid(for: key.next, firstWeekday: 1)?.days.first?.gregorian)
        clock.move(to: nextDay)

        let reopened = makeModel()
        reopened.load()
        #expect(reopened !== firstOpen)
        #expect(reopened.kind == .hijri(key.next))
        #expect(reopened.month?.days.filter(reopened.isToday).count == 1)
    }

    @Test func tickAtPlaceMidnightMovesTheCurrentMonthAndTodayMarker() throws {
        let store = InMemorySettingsStore()
        let calendar = Calendar.gregorian(in: cairo)
        let key = HijriCalendarService(timeZone: cairo).monthKey(containing: PrayerTimeFixtures.day(2026, 7, 15))
        let finalDay = try #require(HijriCalendarService(timeZone: cairo)
            .monthGrid(for: key, firstWeekday: 1)?.days.last?.gregorian)
        let clock = TestClock(try #require(calendar.date(byAdding: .minute, value: 1439, to: finalDay)))
        let month = model(
            place: { place(cairo) },
            calculation: CalculationSettings(config: .default, settingsStore: store),
            repository: StubPrayerTimeRepository(), clock: clock
        )
        month.load()
        #expect(month.kind == .hijri(key))

        clock.move(to: try #require(calendar.date(byAdding: .day, value: 1, to: finalDay)))
        month.tick()

        #expect(month.kind == .hijri(key.next))
        #expect(month.month?.days.filter(month.isToday).count == 1)
    }

    /// The page sleeps to the place's midnight — Cairo's, not the device's — and never more than
    /// a minute, rather than beating every second for content that changes once a day.
    @Test func theWakeIsThePlacesMidnightCappedAtAMinute() throws {
        let calendar = Calendar.gregorian(in: cairo)
        let day = calendar.startOfDay(for: PrayerTimeFixtures.day(2026, 7, 15))
        let clock = TestClock(try #require(calendar.date(byAdding: .hour, value: 23, to: day)))
        let month = model(
            place: { place(cairo) },
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            repository: StubPrayerTimeRepository(), clock: clock
        )
        month.load()
        #expect(month.wakeInterval == .seconds(60))

        let midnight = try #require(calendar.date(byAdding: .day, value: 1, to: day))
        clock.move(to: midnight.addingTimeInterval(-30))
        #expect(month.wakeInterval == .seconds(30))

        // Never a zero beat, even right at (or, between loads, past) the boundary.
        clock.move(to: midnight.addingTimeInterval(5))
        #expect(month.wakeInterval == .seconds(1))
    }

    /// The running page — not only a hand-called `tick()` — turns over at the place's midnight.
    @Test(.timeLimit(.minutes(1)))
    func theRunningPageTurnsOverAtThePlacesMidnight() async throws {
        let calendar = Calendar.gregorian(in: cairo)
        let key = HijriCalendarService(timeZone: cairo).monthKey(containing: PrayerTimeFixtures.day(2026, 7, 15))
        let finalDay = try #require(HijriCalendarService(timeZone: cairo)
            .monthGrid(for: key, firstWeekday: 1)?.days.last?.gregorian)
        let clock = TestClock(try #require(calendar.date(byAdding: .minute, value: 1439, to: finalDay)))
        let month = model(
            place: { place(cairo) },
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            repository: StubPrayerTimeRepository(), clock: clock
        )

        let task = Task { await month.start() }
        while !clock.isTicking { await Task.yield() }
        #expect(month.kind == .hijri(key))
        #expect(month.wakeInterval == .seconds(60))

        clock.tick(after: 60)
        while month.kind == .hijri(key) { await Task.yield() }

        #expect(month.kind == .hijri(key.next))
        #expect(month.month?.days.filter(month.isToday).count == 1)
        task.cancel()
        await task.value
    }
}
