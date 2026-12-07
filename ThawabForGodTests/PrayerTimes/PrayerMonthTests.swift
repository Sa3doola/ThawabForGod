//
//  PrayerMonthTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// The month screen's arithmetic: which days a month has, how months follow one another in both
/// calendars, which month a toggle lands on, and what the header says about the other calendar.
///
/// The Hijri side runs on the real Umm al-Qura services, because the thing under test is that
/// this use case agrees with them. The times come from a stub, because astronomy is not.
@MainActor
struct PrayerMonthTests {

    // MARK: Fixtures

    private static let mecca = Coordinates(latitude: 21.4225, longitude: 39.8262)

    private static func gregorian(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    private static func date(_ year: Int, _ month: Int, _ day: Int, in zone: TimeZone = .gmt) -> Date {
        gregorian(zone).date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func useCase(
        offset: Int = 0,
        zone: TimeZone = .gmt,
        repository: any PrayerTimeRepositoring = MonthStubRepository()
    ) -> GetPrayerMonthUseCase {
        GetPrayerMonthUseCase(
            repository: repository,
            hijriCalendar: HijriCalendarService(timeZone: zone, dayOffset: { offset }),
            hijriDates: HijriDateService(timeZone: zone, events: [], dayOffset: { offset }),
            timeZone: zone
        )
    }

    private func month(
        _ kind: PrayerMonthKind,
        _ useCase: GetPrayerMonthUseCase
    ) throws -> PrayerMonth {
        try #require(useCase.month(kind, coordinates: Self.mecca, config: .default))
    }

    /// Asserts each row is the start of a civil day and the one after the row before it.
    private func expectConsecutiveCivilDays(_ days: [PrayerMonthDay], calendar: Calendar) {
        for day in days {
            #expect(day.date == calendar.startOfDay(for: day.date))
        }
        for (earlier, later) in zip(days, days.dropFirst()) {
            #expect(calendar.date(byAdding: .day, value: 1, to: earlier.date) == later.date)
        }
    }

    // MARK: Hijri months

    @Test func hijriMonthsHaveTwentyNineOrThirtyDaysAndBothOccur() throws {
        let useCase = useCase()
        var kind = PrayerMonthKind.hijri(HijriMonthKey(year: 1447, month: .muharram))
        var lengths: Set<Int> = []

        for _ in 0..<12 {
            let month = try month(kind, useCase)
            #expect([29, 30].contains(month.days.count))
            lengths.insert(month.days.count)
            expectConsecutiveCivilDays(month.days, calendar: Self.gregorian(.gmt))
            kind = try #require(useCase.next(kind))
        }

        #expect(lengths == [29, 30])
    }

    /// Row *n* of a Hijri month is Hijri day *n*: the grid and the date service agree.
    @Test func hijriRowsAreLabelledWithTheirOwnMonth() throws {
        for offset in [-2, 0, 2] {
            let key = HijriMonthKey(year: 1447, month: .ramadan)
            let month = try month(.hijri(key), useCase(offset: offset))

            for (index, day) in month.days.enumerated() {
                #expect(day.hijri == HijriDate(day: index + 1, month: .ramadan, year: 1447))
            }
        }
    }

    /// 1 Muharram 1447 is 26 June 2025 in Umm al-Qura.
    @Test func hijriMonthStartsOnItsCivilDate() throws {
        let month = try month(.hijri(HijriMonthKey(year: 1447, month: .muharram)), useCase())
        #expect(month.days.first?.date == Self.date(2025, 6, 26))
    }

    @Test func hijriYearRollsOverInBothDirections() throws {
        let useCase = useCase()
        let dhulHijjah = PrayerMonthKind.hijri(HijriMonthKey(year: 1447, month: .dhulHijjah))
        let muharram = PrayerMonthKind.hijri(HijriMonthKey(year: 1448, month: .muharram))

        #expect(useCase.next(dhulHijjah) == muharram)
        #expect(useCase.previous(muharram) == dhulHijjah)

        // And the two months meet with no day missing or repeated.
        let before = try month(dhulHijjah, useCase)
        let after = try month(muharram, useCase)
        let calendar = Self.gregorian(.gmt)
        #expect(calendar.date(byAdding: .day, value: 1, to: before.days.last!.date) == after.days.first?.date)
    }

    // MARK: Gregorian months

    @Test func gregorianYearRollsOverInBothDirections() {
        let useCase = useCase()
        let december = PrayerMonthKind.gregorian(GregorianMonthKey(year: 2026, month: 12))
        let january = PrayerMonthKind.gregorian(GregorianMonthKey(year: 2027, month: 1))

        #expect(useCase.next(december) == january)
        #expect(useCase.previous(january) == december)
    }

    @Test func gregorianMonthHasOneRowPerDay() throws {
        let month = try month(.gregorian(GregorianMonthKey(year: 2026, month: 7)), useCase())

        #expect(month.days.count == 31)
        #expect(month.days.first?.date == Self.date(2026, 7, 1))
        #expect(month.days.last?.date == Self.date(2026, 7, 31))
        expectConsecutiveCivilDays(month.days, calendar: Self.gregorian(.gmt))
    }

    @Test func leapFebruaryEndsOnTheTwentyNinth() throws {
        let useCase = useCase()

        let leap = try month(.gregorian(GregorianMonthKey(year: 2028, month: 2)), useCase)
        #expect(leap.days.count == 29)
        #expect(leap.days.last?.date == Self.date(2028, 2, 29))

        let common = try month(.gregorian(GregorianMonthKey(year: 2027, month: 2)), useCase)
        #expect(common.days.count == 28)
    }

    // MARK: Daylight saving

    /// New York moves its clocks on 8 March and 1 November 2026. Each row must still be its own
    /// local midnight, and the month must have exactly one row per calendar day: stepping by
    /// 24 hours would land on 23:00 or 01:00 after the change.
    @Test(arguments: [3, 11])
    func monthContainingAClockChangeKeepsOneRowPerCivilDay(month number: Int) throws {
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let calendar = Self.gregorian(zone)
        let useCase = useCase(zone: zone)

        let month = try month(.gregorian(GregorianMonthKey(year: 2026, month: number)), useCase)

        #expect(month.days.count == (number == 3 ? 31 : 30))
        expectConsecutiveCivilDays(month.days, calendar: calendar)
        let dayNumbers = month.days.map { calendar.component(.day, from: $0.date) }
        #expect(dayNumbers == Array(1...month.days.count))
    }

    @Test func hijriMonthAcrossAClockChangeKeepsOneRowPerCivilDay() throws {
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let useCase = useCase(zone: zone)

        // Whichever Hijri month contains 8 March 2026, the day New York springs forward.
        let kind = useCase.kind(.hijri, containing: Self.date(2026, 3, 8, in: zone))
        let month = try month(kind, useCase)

        expectConsecutiveCivilDays(month.days, calendar: Self.gregorian(zone))
    }

    // MARK: Toggling

    @Test func toggleKeepsTodayWhenTodayIsShown() {
        let useCase = useCase()
        let today = Self.date(2026, 7, 20)
        let july = PrayerMonthKind.gregorian(GregorianMonthKey(year: 2026, month: 7))

        let hijri = useCase.toggled(july, today: today)

        #expect(hijri == useCase.kind(.hijri, containing: today))
        #expect(useCase.toggled(hijri, today: today) == july)
    }

    @Test func toggleUsesTheFirstDayWhenTodayIsElsewhere() throws {
        let useCase = useCase()
        let today = Self.date(2026, 7, 20)
        let january = PrayerMonthKind.gregorian(GregorianMonthKey(year: 2027, month: 1))

        let hijri = useCase.toggled(january, today: today)

        // The Hijri month that 1 January 2027 falls in, which overlaps the month being left.
        #expect(hijri == useCase.kind(.hijri, containing: Self.date(2027, 1, 1)))
        #expect(try month(hijri, useCase).contains(Self.date(2027, 1, 1), calendar: Self.gregorian(.gmt)))

        // And back: the Hijri month's first day decides which Gregorian month it lands on.
        let firstDay = try #require(try month(hijri, useCase).days.first?.date)
        #expect(useCase.toggled(hijri, today: today) == useCase.kind(.gregorian, containing: firstDay))
    }

    /// The day offset moves where a Hijri month begins by up to two days either way. Toggling
    /// on the boundary must follow the *shifted* month, so the first day of Muharram lands in
    /// Muharram and the day before it lands in Dhu al-Hijjah, whatever the offset.
    @Test(arguments: [-2, -1, 0, 1, 2])
    func toggleFollowsTheOffsetShiftedBoundary(offset: Int) throws {
        let useCase = useCase(offset: offset)
        let calendar = Self.gregorian(.gmt)
        let muharram = HijriMonthKey(year: 1448, month: .muharram)

        let firstDay = try #require(try month(.hijri(muharram), useCase).days.first?.date)
        let dayBefore = try #require(calendar.date(byAdding: .day, value: -1, to: firstDay))

        let onTheFirst = useCase.kind(.gregorian, containing: firstDay)
        #expect(useCase.toggled(onTheFirst, today: firstDay) == .hijri(muharram))

        let onTheDayBefore = useCase.kind(.gregorian, containing: dayBefore)
        #expect(useCase.toggled(onTheDayBefore, today: dayBefore) == .hijri(muharram.previous))
    }

    // MARK: The header

    @Test func hijriMonthIsLabelledWithItsGregorianSpan() throws {
        let month = try month(.hijri(HijriMonthKey(year: 1447, month: .muharram)), useCase())

        guard case .gregorian(let first, let last) = month.otherCalendarRange else {
            Issue.record("A Hijri month must be labelled in Gregorian")
            return
        }
        #expect(first == month.days.first?.date)
        #expect(last == month.days.last?.date)
    }

    /// 1 Muharram 1448 falls in June 2026, so June spans two Hijri years and the header says both.
    @Test func gregorianMonthAcrossAHijriNewYearNamesBothYears() throws {
        let useCase = useCase()
        let newYear = try #require(
            try month(.hijri(HijriMonthKey(year: 1448, month: .muharram)), useCase).days.first?.date
        )
        let month = try month(useCase.kind(.gregorian, containing: newYear), useCase)

        guard case .hijri(let first, let last) = month.otherCalendarRange else {
            Issue.record("A Gregorian month must be labelled in Hijri")
            return
        }
        #expect(first.year == 1447)
        #expect(last.year == 1448)

        let text = DateRangeText.hijri(
            from: first,
            to: last,
            localized: { $0.rawValue },
            number: { value, _ in String(value) }
        )
        #expect(text.contains("1447"))
        #expect(text.contains("1448"))
    }

    // MARK: Polar days

    @Test func uncomputableDayIsARowWithoutTimes() throws {
        let polar = Self.date(2026, 7, 10)
        let repository = MonthStubRepository(uncomputable: [polar])

        let month = try month(.gregorian(GregorianMonthKey(year: 2026, month: 7)), useCase(repository: repository))

        #expect(month.days.count == 31)
        #expect(month.days[9].date == polar)
        #expect(month.days[9].schedule == nil)
        #expect(month.days.filter { $0.schedule == nil }.count == 1)
    }

    // MARK: The edges of the supported range

    @Test func navigationStopsAtTheSupportedHijriYears() {
        let useCase = useCase()
        let years = HijriCalendarService().supportedYears

        let last = PrayerMonthKind.hijri(HijriMonthKey(year: years.upperBound, month: .dhulHijjah))
        let first = PrayerMonthKind.hijri(HijriMonthKey(year: years.lowerBound, month: .muharram))

        #expect(useCase.next(last) == nil)
        #expect(useCase.previous(first) == nil)
        #expect(useCase.previous(last) != nil)
        #expect(useCase.next(first) != nil)
        #expect(useCase.month(.hijri(HijriMonthKey(year: years.upperBound + 1, month: .muharram)),
                              coordinates: Self.mecca, config: .default) == nil)
    }

    /// The first and last Hijri months of the table share their Gregorian months with days the
    /// table does not have (April 1900, November 2077), so neither of those can load. The
    /// Gregorian months a reader can reach at the edges are the ones toggling lands on: they must
    /// load, and nothing beyond them may.
    @Test(arguments: [-2, -1, 0, 1, 2])
    func boundaryGregorianMonthsLoadAndNothingPastThemDoes(offset: Int) throws {
        let useCase = useCase(offset: offset)
        let years = HijriCalendarService().supportedYears
        let elsewhere = Self.date(2026, 7, 20)

        let opening = useCase.toggled(.hijri(HijriMonthKey(year: years.lowerBound, month: .muharram)), today: elsewhere)
        let closing = useCase.toggled(.hijri(HijriMonthKey(year: years.upperBound, month: .dhulHijjah)), today: elsewhere)

        let openingMonth = try month(opening, useCase)
        let closingMonth = try month(closing, useCase)
        #expect(!openingMonth.days.isEmpty)
        #expect(!closingMonth.days.isEmpty)

        #expect(useCase.previous(opening) == nil)
        #expect(useCase.next(closing) == nil)
    }

    /// The reviewer's two cases, pinned: with no offset, Muharram 1318 begins on 30 April 1900
    /// and Dhu al-Hijjah 1500 ends on 16 November 2077, and the toggle steps inward past both.
    @Test func toggleAtTheEdgesStepsInwardToALoadableMonth() throws {
        let useCase = useCase()
        let years = HijriCalendarService().supportedYears
        let firstHijri = PrayerMonthKind.hijri(HijriMonthKey(year: years.lowerBound, month: .muharram))
        let lastHijri = PrayerMonthKind.hijri(HijriMonthKey(year: years.upperBound, month: .dhulHijjah))

        #expect(try month(firstHijri, useCase).days.first?.date == Self.date(1900, 4, 30))
        #expect(try month(lastHijri, useCase).days.last?.date == Self.date(2077, 11, 16))

        #expect(!useCase.isSupported(.gregorian(GregorianMonthKey(year: 1900, month: 4))))
        #expect(!useCase.isSupported(.gregorian(GregorianMonthKey(year: 2077, month: 11))))

        let elsewhere = Self.date(2026, 7, 20)
        #expect(useCase.toggled(firstHijri, today: elsewhere) == .gregorian(GregorianMonthKey(year: 1900, month: 5)))
        #expect(useCase.toggled(lastHijri, today: Self.date(2077, 11, 16))
                == .gregorian(GregorianMonthKey(year: 2077, month: 10)))
    }

    /// Whichever day of a boundary Hijri month is today, and whatever the offset, toggling lands
    /// on a month that loads, and toggling back from there does too.
    @Test(arguments: [-2, -1, 0, 1, 2])
    func toggleFromEachBoundaryHijriMonthAlwaysLoads(offset: Int) throws {
        let useCase = useCase(offset: offset)
        let years = HijriCalendarService().supportedYears
        let boundaries: [PrayerMonthKind] = [
            .hijri(HijriMonthKey(year: years.lowerBound, month: .muharram)),
            .hijri(HijriMonthKey(year: years.upperBound, month: .dhulHijjah)),
        ]

        for boundary in boundaries {
            let days = try month(boundary, useCase).days.map(\.date)
            // Every day as today, plus a today outside the month (the first-day anchor).
            for today in days + [Self.date(2026, 7, 20)] {
                let gregorian = useCase.toggled(boundary, today: today)
                #expect(useCase.month(gregorian, coordinates: Self.mecca, config: .default) != nil,
                        "\(boundary) on \(today) toggled to \(gregorian), which does not load")

                let back = useCase.toggled(gregorian, today: today)
                #expect(useCase.month(back, coordinates: Self.mecca, config: .default) != nil,
                        "\(gregorian) on \(today) toggled back to \(back), which does not load")
            }
        }
    }
}

// MARK: - DateRangeText

@MainActor
struct DateRangeTextTests {

    private let start = DateRangeText.isolateStart
    private let end = DateRangeText.isolateEnd

    private func latin(_ value: Int, _ grouped: Bool) -> String { String(value) }

    private static let arabicIndicFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: NumberSystem.arabicIndic.localeIdentifier)
        formatter.numberStyle = .none
        return formatter
    }()

    private func arabicIndic(_ value: Int, _ grouped: Bool) -> String {
        Self.arabicIndicFormatter.usesGroupingSeparator = grouped
        return Self.arabicIndicFormatter.string(from: NSNumber(value: value)) ?? ""
    }

    private func endpoint(_ day: Int, _ month: Int, _ year: Int, _ name: String) -> DateRangeText.Endpoint {
        DateRangeText.Endpoint(day: day, month: month, year: year, monthName: name)
    }

    @Test func sameMonthSaysTheMonthAndYearOnce() {
        let text = DateRangeText.string(
            from: endpoint(1, 3, 2026, "March"),
            to: endpoint(31, 3, 2026, "March"),
            number: latin
        )
        #expect(text == "\(start)1\(end) – \(start)31 March 2026\(end)")
    }

    @Test func sameYearSaysTheYearOnce() {
        let text = DateRangeText.string(
            from: endpoint(6, 7, 2026, "July"),
            to: endpoint(4, 8, 2026, "August"),
            number: latin
        )
        #expect(text == "\(start)6 July\(end) – \(start)4 August 2026\(end)")
    }

    @Test func differentYearsSayBoth() {
        let text = DateRangeText.string(
            from: endpoint(20, 12, 2026, "December"),
            to: endpoint(18, 1, 2027, "January"),
            number: latin
        )
        #expect(text == "\(start)20 December 2026\(end) – \(start)18 January 2027\(end)")
    }

    @Test func gregorianRangeInArabicIndicDigits() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let first = calendar.date(from: DateComponents(year: 2026, month: 7, day: 6))!
        let last = calendar.date(from: DateComponents(year: 2026, month: 8, day: 4))!

        let text = DateRangeText.gregorian(
            from: first,
            to: last,
            calendar: calendar,
            monthName: { calendar.component(.month, from: $0) == 7 ? "يوليو" : "أغسطس" },
            number: arabicIndic
        )

        #expect(text == "\(start)٦ يوليو\(end) – \(start)٤ أغسطس ٢٠٢٦\(end)")
    }

    @Test func hijriRangeInArabicIndicDigitsAcrossAYear() {
        let text = DateRangeText.hijri(
            from: HijriDate(day: 16, month: .dhulHijjah, year: 1447),
            to: HijriDate(day: 14, month: .muharram, year: 1448),
            localized: { $0 == .hijriMonthDhulHijjah ? "ذو الحجة" : "محرم" },
            number: arabicIndic
        )

        // The year is ungrouped: ١٤٤٧, never ١٬٤٤٧.
        #expect(text == "\(start)١٦ ذو الحجة ١٤٤٧\(end) – \(start)١٤ محرم ١٤٤٨\(end)")
    }

    @Test func yearsAreNeverGrouped() {
        let text = DateRangeText.string(
            from: endpoint(1, 1, 2026, "January"),
            to: endpoint(2, 2, 2026, "February"),
            number: { value, grouped in grouped ? "g\(value)" : "\(value)" }
        )
        #expect(text.contains("2026"))
        #expect(!text.contains("g2026"))
    }
}

// MARK: - Doubles

/// Answers every day with the same fixed times, except the days it is told are uncomputable.
nonisolated private struct MonthStubRepository: PrayerTimeRepositoring {
    var uncomputable: Set<Date> = []

    func schedule(
        for coordinates: Coordinates,
        date: Date,
        config: CalculationConfig,
        in timeZone: TimeZone
    ) throws -> PrayerSchedule {
        if uncomputable.contains(date) {
            throw PrayerTimeError.notComputable(date)
        }
        return PrayerSchedule(day: date, times: [PrayerTime(prayer: .fajr, date: date)])
    }
}
