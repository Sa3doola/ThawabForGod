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

    @Test func bothHeadersFollowSelectedArabicIndicDigits() {
        let store = InMemorySettingsStore()
        let l10n = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .arabic
        )
        l10n.select(numberSystem: .arabicIndic)
        let calendar = Calendar.gregorian(in: cairo)
        let first = calendar.date(from: DateComponents(year: 2026, month: 7, day: 6))!
        let last = calendar.date(from: DateComponents(year: 2026, month: 8, day: 4))!
        let gregorian = l10n.prayerMonthRange(.gregorian(first: first, last: last), in: cairo)
        let hijri = l10n.prayerMonthRange(
            .hijri(first: HijriDate(day: 16, month: .rajab, year: 1447),
                   last: HijriDate(day: 14, month: .shaban, year: 1447)), in: cairo
        )
        for text in [gregorian, hijri] {
            #expect(text.contains("١٤") || text.contains("٢٠٢٦"))
            #expect(text.contains(DateRangeText.isolateStart))
            #expect(text.contains(DateRangeText.isolateEnd))
            #expect(!text.contains("2026"))
        }
    }
}
