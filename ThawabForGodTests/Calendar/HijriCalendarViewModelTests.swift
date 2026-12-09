//
//  HijriCalendarViewModelTests.swift
//  ThawabForGodTests
//

import Foundation
import SwiftUI // NavigationPath.count
import Testing
@testable import ThawabForGod

@MainActor
struct HijriCalendarViewModelTests {

    private static let gregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        Self.gregorian.date(from: DateComponents(year: y, month: m, day: d))!
    }

    /// Wednesday 2 July 2025, which is 7 Muharram 1447 on Umm al-Qura with no offset.
    private func makeViewModel(
        store: InMemorySettingsStore = InMemorySettingsStore(),
        offset: Int = 0
    ) -> HijriCalendarViewModel {
        let months = HijriCalendarService(timeZone: .gmt, dayOffset: { offset })
        return HijriCalendarViewModel(
            calendar: months,
            occasions: ResolveOccasionDatesUseCase(
                repository: BundledOccasionsRepository(),
                calendar: months,
                dayOffset: { offset }
            ),
            moon: GetMoonInfoUseCase(
                moon: AstronomicalMoonCalculator(),
                schedule: GetPrayerScheduleUseCase(repository: PrayerTimeRepository(engine: PrayerTimeEngine()))
            ),
            hijriDates: HijriDateService(timeZone: .gmt, dayOffset: { offset }),
            settingsStore: store,
            coordinates: { .makkah },
            config: { .default },
            clock: TestClock(date(2025, 7, 2).addingTimeInterval(12 * 3600)),
            timeZone: .gmt,
            locale: Locale(identifier: "en_US")
        )
    }

    // MARK: Where it starts

    @Test func startsOnTodaysMonthWithTodaySelected() {
        let model = makeViewModel()

        #expect(model.visibleMonth == HijriMonthKey(year: 1447, month: .muharram))
        #expect(model.selectedDay == date(2025, 7, 2))
        #expect(model.isToday(date(2025, 7, 2)))
        #expect(model.hijriDate(of: model.selectedDay).day == 7)
    }

    @Test func todayIsOnlyNeededAwayFromTheCurrentMonth() {
        let model = makeViewModel()
        #expect(model.isShowingCurrentMonth)

        model.step(by: 1)
        #expect(!model.isShowingCurrentMonth)

        model.goToToday()
        #expect(model.isShowingCurrentMonth)
    }

    @Test func spanOfAMonthCoversItsFirstAndLastCivilDay() throws {
        let span = try #require(makeViewModel().gregorianSpan(of: HijriMonthKey(year: 1447, month: .muharram)))
        #expect(span.first == date(2025, 6, 26))
        #expect(span.last == date(2025, 7, 25))
    }

    @Test func revealingADayBringsItsMonthIntoView() {
        let model = makeViewModel()

        model.reveal(date(2025, 9, 1))

        #expect(model.visibleMonth.month == .rabiAlAwwal)
        #expect(model.isSelected(date(2025, 9, 1)))

        model.goToToday()
        #expect(model.visibleMonth == HijriMonthKey(year: 1447, month: .muharram))
        #expect(model.selectedDay == date(2025, 7, 2))
    }

    @Test func steppingMovesByMonthsAndStopsAtTheEnds() {
        let model = makeViewModel()

        model.step(by: 1)
        #expect(model.visibleMonth == HijriMonthKey(year: 1447, month: .safar))
        model.step(by: -2)
        #expect(model.visibleMonth == HijriMonthKey(year: 1446, month: .dhulHijjah))

        model.show(HijriMonthKey(year: 1600, month: .muharram))
        #expect(model.visibleMonth == HijriMonthKey(year: 1446, month: .dhulHijjah))
        #expect(model.months.first == HijriMonthKey(year: model.supportedYears.lowerBound, month: .muharram))
        #expect(model.months.count == model.supportedYears.count * 12)
    }

    // MARK: Markers

    @Test func ashuraGetsTheLoudDotAndMondaysTheQuietOne() throws {
        let model = makeViewModel()
        let grid = try #require(model.grid(for: HijriMonthKey(year: 1447, month: .muharram)))
        let markers = model.markers(in: grid)

        // 10 Muharram 1447 is Saturday 5 July 2025.
        #expect(markers[date(2025, 7, 5)]?.hasOccasion == true)
        // Monday 30 June is 4 Muharram: nothing but the weekly fast.
        #expect(markers[date(2025, 6, 30)] == DayMarker(hasOccasion: false, hasRecurring: true))
        // Tuesday 1 July carries nothing at all.
        #expect(markers[date(2025, 7, 1)] == nil)
    }

    @Test func occasionsOnADayListOneOffsFirst() {
        let model = makeViewModel()

        let ids = model.occasions(on: date(2025, 7, 5)).map(\.id)
        #expect(ids.first == "ashura")

        // Monday 30 June: only the recurring fast.
        #expect(model.occasions(on: date(2025, 6, 30)).map(\.id) == ["monday_thursday"])
    }

    /// `occasions(on:)` reads a per-day index now; before, it scanned the whole year for every
    /// cell. The grid's accessibility labels are built from it, so the answer must be the old
    /// scan's to the letter — same occasions, same order — on every day, at every offset.
    @Test(arguments: [-1, 0, 2])
    func theIndexedLookupMatchesTheYearScanOnEveryDay(offset: Int) {
        let model = makeViewModel(offset: offset)
        let months = HijriCalendarService(timeZone: .gmt, dayOffset: { offset })
        let resolver = ResolveOccasionDatesUseCase(
            repository: BundledOccasionsRepository(),
            calendar: months,
            dayOffset: { offset }
        )
        let gregorian = Self.gregorian

        // The scan `occasions(on:)` used to run, verbatim.
        func scanned(_ day: Date) -> [String] {
            let start = gregorian.startOfDay(for: day)
            let year = months.monthKey(containing: start).year
            let found = resolver(hijriYear: year).filter { occurrence in
                occurrence.days.contains { gregorian.isDate($0.gregorian, inSameDayAs: start) }
            }
            return found.map(\.occasion).sorted { !$0.isRecurring && $1.isRecurring }.map(\.id)
        }

        // 1446 and 1447 — two whole years, so the turn of the year is crossed too.
        var day = date(2024, 7, 1)
        var checked = 0
        var withOccasions = 0
        while day < date(2026, 6, 20) {
            let expected = scanned(day)
            #expect(model.occasions(on: day).map(\.id) == expected, "\(day)")
            // An hour into the day is the same day: the lookup is by civil day, not by instant.
            #expect(model.occasions(on: day.addingTimeInterval(3600)).map(\.id) == expected)
            checked += 1
            if !expected.isEmpty { withOccasions += 1 }
            day = gregorian.date(byAdding: .day, value: 1, to: day)!
        }
        #expect(checked > 700)
        #expect(withOccasions > 100)
    }

    @Test func theOffsetMovesTheMarkersToo() throws {
        let model = makeViewModel(offset: 1)
        let grid = try #require(model.grid(for: HijriMonthKey(year: 1447, month: .muharram)))
        let markers = model.markers(in: grid)

        // With the label a day ahead, 10 Muharram is a civil day earlier.
        #expect(markers[date(2025, 7, 4)]?.hasOccasion == true)
        #expect(model.hijriDate(of: date(2025, 7, 4)).day == 10)
    }

    // MARK: Layout and preferences

    @Test func theWeekStartDecidesTheColumnsAndTheBlanks() throws {
        let model = makeViewModel()
        let key = HijriMonthKey(year: 1447, month: .muharram)

        model.weekStart = .sunday
        #expect(model.columnWeekdays == [1, 2, 3, 4, 5, 6, 7])
        // 1 Muharram 1447 is Thursday 26 June 2025.
        #expect(try #require(model.grid(for: key)).leadingBlanks == 4)

        model.weekStart = .monday
        #expect(model.columnWeekdays == [2, 3, 4, 5, 6, 7, 1])
        #expect(try #require(model.grid(for: key)).leadingBlanks == 3)

        model.weekStart = .saturday
        #expect(model.columnWeekdays.first == 7)
        #expect(try #require(model.grid(for: key)).leadingBlanks == 5)
    }

    @Test func preferencesAreWrittenOnlyWhenChosen() {
        let store = InMemorySettingsStore()
        let model = makeViewModel(store: store)

        #expect(model.showGregorian == false)
        #expect(model.weekStart == .locale)
        #expect(store.bool(for: .showGregorianInCalendar) == nil)
        #expect(store.string(for: .calendarWeekStart) == nil)

        model.showGregorian = false
        #expect(store.bool(for: .showGregorianInCalendar) == nil)

        model.showGregorian = true
        model.weekStart = .monday
        #expect(store.bool(for: .showGregorianInCalendar) == true)
        #expect(store.string(for: .calendarWeekStart) == "monday")

        #expect(makeViewModel(store: store).showGregorian)
        #expect(makeViewModel(store: store).weekStart == .monday)
    }

    // MARK: The moon

    @Test func theMoonIsReadAtMaghribOfTheDay() {
        let model = makeViewModel()

        // Full moon on 10 July 2025 (~20:36 UTC); read at Maghrib the same evening.
        let full = model.moon(on: date(2025, 7, 10))
        #expect(full.illuminatedFraction > 0.97)
        #expect(full.phase == .fullMoon)

        let new = model.moon(on: date(2025, 6, 25))
        #expect(new.illuminatedFraction < 0.03)
    }
}

@MainActor
struct HijriOffsetWiringTests {

    @Test func theContainersHijriDateFollowsTheStoredOffset() throws {
        func container(offset: Double?) throws -> AppContainer {
            AppContainer(
                settingsStore: InMemorySettingsStore(
                    bools: [.onboardingCompleted: true],
                    doubles: offset.map { [.hijriDayOffset: $0] } ?? [:]
                ),
                persistence: try PersistenceController(inMemory: true),
                locationService: MockLocationService(),
                notificationService: MockNotificationService(),
                registersBackgroundRefresh: false
            )
        }
        let day = Date(timeIntervalSince1970: 1_751_457_600) // 2 July 2025, 12:00 UTC

        let plain = try container(offset: nil).hijriDates.hijriComponents(for: day)
        let shifted = try container(offset: 2).hijriDates.hijriComponents(for: day)

        #expect(shifted.day == plain.day + 2)
    }

    @Test func theCalendarLinkPushesTheCalendarOntoHome() throws {
        let container = AppContainer(
            settingsStore: InMemorySettingsStore(bools: [.onboardingCompleted: true]),
            persistence: try PersistenceController(inMemory: true),
            locationService: MockLocationService(),
            notificationService: MockNotificationService(),
            registersBackgroundRefresh: false
        )
        container.router.selectedTab = .quran

        container.open(DeepLink.calendar)
        #expect(container.router.selectedTab == .home)
        #expect(container.homeCoordinator.path.count == 1)

        // Opening it again replaces rather than stacks.
        container.open(DeepLink.calendar)
        #expect(container.homeCoordinator.path.count == 1)
    }
}

@MainActor
struct CalendarPolishTests {

    private static var gregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        Self.gregorian.date(from: DateComponents(year: y, month: m, day: d))!
    }

    private func text(_ first: Date, _ last: Date) -> String {
        GregorianMonthSpan.text(
            first: first, last: last, calendar: Self.gregorian,
            monthName: { "m\(Self.gregorian.component(.month, from: $0))" },
            year: { "y\($0)" }
        )
    }

    @Test func spanNamesOneMonthTwoMonthsOrTwoYears() {
        #expect(text(date(2026, 10, 3), date(2026, 10, 30)) == "m10 y2026")
        #expect(text(date(2026, 10, 12), date(2026, 11, 10)) == "m10 – m11 y2026")
        #expect(text(date(2026, 12, 20), date(2027, 1, 18)) == "m12 y2026 – m1 y2027")
    }

    /// The calendar's header used to build a `LLLL` formatter on every redraw; it now asks the
    /// formatting service's cached one. Same names, every month, both languages, two zones.
    @Test(arguments: AppLanguage.allCases)
    func cachedMonthNameMatchesTheFormatterTheHeaderBuilt(language: AppLanguage) throws {
        let service = LocaleTimeFormattingService()
        for zone in [TimeZone.gmt, try #require(TimeZone(identifier: "America/Los_Angeles"))] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone

            let formatter = DateFormatter()
            formatter.locale = language.locale
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.setLocalizedDateFormatFromTemplate("LLLL")

            for month in 1...12 {
                // Just after midnight on the 1st, where a zone mix-up would name the month before.
                let day = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: 1, minute: 1)))
                #expect(service.monthName(day, in: zone, language: language) == formatter.string(from: day))
            }
        }
    }

    @Test func spanIsInArabicWithArabicIndicDigits() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar")
        formatter.calendar = Self.gregorian
        formatter.timeZone = .gmt
        formatter.setLocalizedDateFormatFromTemplate("LLLL")

        let line = GregorianMonthSpan.text(
            first: date(2026, 10, 12), last: date(2026, 11, 10), calendar: Self.gregorian,
            monthName: formatter.string(from:),
            year: { LocaleNumberFormattingService().string(from: $0, grouped: false, system: .arabicIndic) }
        )
        #expect(line == "أكتوبر – نوفمبر ٢٠٢٦")
    }
}
