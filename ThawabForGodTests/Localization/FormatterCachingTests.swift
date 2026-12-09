//
//  FormatterCachingTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// The formatting services build their formatters on first use and keep them. That is a
/// performance change and nothing else, so these pin it as one: every answer the cached services
/// give must be byte-for-byte what a formatter built fresh for that one call gives.
///
/// The `Reference` recipes below are the services' configurations as they stood before the
/// caching, copied rather than shared — sharing them would make the comparison a tautology. A
/// cache that hands one key's formatter to another (the wrong digits, the wrong clock, another
/// city's zone) fails here, which the existing behavioural tests would mostly not notice.
struct FormatterCachingTests {

    // MARK: Fixtures

    private static let instants: [Date] = {
        let utc = Calendar.gregorian(in: .gmt)
        let parts: [(Int, Int, Int, Int, Int)] = [
            (2026, 1, 1, 0, 0),
            (2026, 3, 8, 6, 59),     // around a US daylight-saving change
            (2026, 6, 15, 5, 42),
            (2026, 7, 31, 23, 0),    // a civil month boundary in some zones and not others
            (2026, 10, 25, 0, 30),   // around a European daylight-saving change
            (2026, 12, 31, 21, 15),
            (2027, 2, 28, 12, 0)
        ]
        return parts.map { year, month, day, hour, minute in
            utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
        }
    }()

    /// The device's zone (the `autoupdatingCurrent` path) and a spread of others, including a
    /// half-hour and a forty-five-minute offset.
    private static let zones: [TimeZone] = [
        .autoupdatingCurrent,
        TimeZone(identifier: "Asia/Riyadh")!,
        TimeZone(identifier: "America/New_York")!,
        TimeZone(identifier: "Africa/Cairo")!,
        TimeZone(identifier: "Asia/Kolkata")!,
        TimeZone(identifier: "Pacific/Chatham")!
    ]

    // MARK: Time service

    @Test func clockTimesMatchFreshFormatters() {
        let service = LocaleTimeFormattingService()

        // Clock-major and then language-major, so the cache is filled in one order and read in
        // another: a key collision would surface as the second loop reading the first's formatter.
        for clock in ClockFormat.allCases {
            for system in NumberSystem.allCases {
                for language in AppLanguage.allCases {
                    for date in Self.instants {
                        #expect(
                            service.timeString(from: date, language: language, system: system, clock: clock)
                                == Reference.time(date, language, system, clock, zone: nil)
                        )
                    }
                }
            }
        }

        for language in AppLanguage.allCases {
            for system in NumberSystem.allCases {
                for clock in ClockFormat.allCases {
                    for zone in Self.zones {
                        for date in Self.instants {
                            #expect(
                                service.timeString(
                                    from: date, language: language, system: system, clock: clock, timeZone: zone
                                ) == Reference.time(date, language, system, clock, zone: zone),
                                "\(language)/\(system)/\(clock) in \(zone.identifier)"
                            )
                        }
                    }
                }
            }
        }
    }

    @Test func datesMatchFreshFormatters() {
        let service = LocaleTimeFormattingService()

        for zone in Self.zones {
            for system in NumberSystem.allCases {
                for language in AppLanguage.allCases {
                    for date in Self.instants {
                        #expect(
                            service.dateString(from: date, language: language, system: system, timeZone: zone)
                                == Reference.date(date, language, system, zone: zone),
                            "\(language)/\(system) in \(zone.identifier)"
                        )
                        #expect(
                            service.dateString(from: date, language: language, system: system)
                                == Reference.date(date, language, system, zone: nil)
                        )
                        #expect(
                            service.shortDateString(from: date, language: language, system: system)
                                == Reference.shortDate(date, language, system)
                        )
                        #expect(
                            service.weekdayString(from: date, language: language)
                                == Reference.weekday(date, language)
                        )
                        #expect(
                            service.monthName(date, in: zone, language: language)
                                == Reference.month(date, language, zone: zone)
                        )
                    }
                }
            }
        }
    }

    @Test func countdownsAndCalendarNumbersMatchFreshFormatters() {
        let service = LocaleTimeFormattingService()
        let intervals: [TimeInterval] = [-5, 0, 0.9, 59.9, 60, 61, 599, 3599, 3600, 3661, 36_000, 4_442_400]

        for system in NumberSystem.allCases {
            for interval in intervals {
                #expect(
                    service.countdownString(from: interval, system: system)
                        == Reference.countdown(interval, system, brief: false)
                )
                #expect(
                    service.briefCountdownString(from: interval, system: system)
                        == Reference.countdown(interval, system, brief: true)
                )
            }

            for value in [0, 1, 9, 10, 29, 30, 31, 1447, 2026] {
                #expect(
                    service.calendarNumberString(value, system: system)
                        == Reference.plain(system).string(from: NSNumber(value: value))
                )
            }
        }
    }

    /// The cache is the one mutable thing the services hold, so it is the one thing a concurrent
    /// first use could get wrong. Many tasks asking for every key at once must each get the answer
    /// a single caller gets.
    @Test func concurrentFirstUseGivesTheSameAnswers() async {
        let service = LocaleTimeFormattingService()
        let date = Self.instants[2]
        let cairo = TimeZone(identifier: "Africa/Cairo")!

        let expected = Set(ClockFormat.allCases.flatMap { clock in
            NumberSystem.allCases.flatMap { system in
                AppLanguage.allCases.map { language in
                    Reference.time(date, language, system, clock, zone: cairo)
                        + Reference.time(date, language, system, clock, zone: nil)
                        + Reference.countdown(3661, system, brief: false)
                }
            }
        })

        let produced = await withTaskGroup(of: [String].self) { group in
            for _ in 0..<16 {
                group.addTask {
                    ClockFormat.allCases.flatMap { clock in
                        NumberSystem.allCases.flatMap { system in
                            AppLanguage.allCases.map { language in
                                service.timeString(
                                    from: date, language: language, system: system, clock: clock, timeZone: cairo
                                )
                                    + service.timeString(from: date, language: language, system: system, clock: clock)
                                    + service.countdownString(from: 3661, system: system)
                            }
                        }
                    }
                }
            }
            var all: Set<String> = []
            for await strings in group { all.formUnion(strings) }
            return all
        }

        #expect(produced == expected)
    }

    // MARK: Number service

    @Test func decimalsMatchFreshFormatters() {
        let service = LocaleNumberFormattingService()
        let values: [Double] = [0, -0.05, 0.05, 0.25, 1.5, 2.5, 21.4225, 39.8262, -73.9857, 56.6, 135.05, 359.95, 1234.5678]

        // Digit count outermost, so each count's formatter is built and then a different count is
        // asked for before the next value — a cache keyed on the system alone would fail.
        for fractionDigits in 0...3 {
            for value in values {
                for system in NumberSystem.allCases {
                    #expect(
                        service.string(from: value, fractionDigits: fractionDigits, system: system)
                            == Reference.decimal(value, fractionDigits, system),
                        "\(value) to \(fractionDigits) in \(system)"
                    )
                }
            }
        }

        // And back again, reading only from the cache.
        for value in values {
            #expect(
                service.string(from: value, fractionDigits: 1, system: .arabicIndic)
                    == Reference.decimal(value, 1, .arabicIndic)
            )
        }
    }

    /// The widget's formatting goes through process-wide services now. Two styles side by side
    /// must still each get their own digits, clock and zone.
    @Test func widgetLocalizationMatchesFreshFormatters() {
        let riyadh = TimeZone(identifier: "Asia/Riyadh")!
        let date = Self.instants[2]

        for language in AppLanguage.allCases {
            for system in NumberSystem.allCases {
                for clock in ClockFormat.allCases {
                    let l10n = WidgetLocalization(
                        NextPrayerSnapshot.Style(
                            numberSystem: system,
                            clockFormat: clock,
                            accent: .fallback,
                            language: language,
                            timeZone: riyadh
                        )
                    )

                    #expect(l10n.time(date) == Reference.time(date, language, system, clock, zone: riyadh))
                    #expect(l10n.date(date) == Reference.date(date, language, system, zone: nil))
                    #expect(l10n.shortDate(date) == Reference.shortDate(date, language, system))
                    #expect(l10n.countdown(3661) == Reference.countdown(3661, system, brief: false))
                }
            }
        }
    }
}

// MARK: - Reference recipes

/// The formatters as they were configured before the caching — one built fresh per call.
private enum Reference {

    static func locale(_ language: AppLanguage, _ system: NumberSystem) -> Locale {
        Locale(identifier: "\(language.rawValue)@numbers=\(system.numberingSystemTag)")
    }

    static func isDevice(_ zone: TimeZone?) -> Bool {
        zone == nil || zone!.identifier == TimeZone.autoupdatingCurrent.identifier
    }

    static func time(
        _ date: Date, _ language: AppLanguage, _ system: NumberSystem, _ clock: ClockFormat, zone: TimeZone?
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale(language, system)
        if isDevice(zone) {
            formatter.timeZone = .autoupdatingCurrent
            formatter.setLocalizedDateFormatFromTemplate(clock.dateFormatTemplate)
        } else {
            formatter.setLocalizedDateFormatFromTemplate(clock.dateFormatTemplate)
            formatter.timeZone = zone
        }
        return formatter.string(from: date)
    }

    static func date(_ date: Date, _ language: AppLanguage, _ system: NumberSystem, zone: TimeZone?) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale(language, system)
        if let zone, !isDevice(zone) {
            formatter.calendar = .gregorian(in: zone)
            formatter.setLocalizedDateFormatFromTemplate("dMMMMy")
            formatter.timeZone = zone
        } else {
            formatter.timeZone = .autoupdatingCurrent
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.setLocalizedDateFormatFromTemplate("dMMMMy")
        }
        return formatter.string(from: date)
    }

    static func shortDate(_ date: Date, _ language: AppLanguage, _ system: NumberSystem) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale(language, system)
        formatter.timeZone = .autoupdatingCurrent
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        return formatter.string(from: date)
    }

    static func weekday(_ date: Date, _ language: AppLanguage) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.rawValue)
        formatter.timeZone = .autoupdatingCurrent
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.setLocalizedDateFormatFromTemplate("EEEEE")
        return formatter.string(from: date)
    }

    /// Always the zoned recipe, with Latin digits — the month name has no digits to choose.
    static func month(_ date: Date, _ language: AppLanguage, zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale(language, .latin)
        formatter.calendar = .gregorian(in: zone)
        formatter.setLocalizedDateFormatFromTemplate("LLLL")
        formatter.timeZone = zone
        return formatter.string(from: date)
    }

    static func integer(_ system: NumberSystem, minimumIntegerDigits: Int) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: system.localeIdentifier)
        formatter.numberStyle = .none
        formatter.minimumIntegerDigits = minimumIntegerDigits
        formatter.usesGroupingSeparator = false
        return formatter
    }

    static func plain(_ system: NumberSystem) -> NumberFormatter {
        integer(system, minimumIntegerDigits: 1)
    }

    static func countdown(_ interval: TimeInterval, _ system: NumberSystem, brief: Bool) -> String {
        let total = Int(max(0, interval).rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        let plain = plain(system)
        let padded = integer(system, minimumIntegerDigits: 2)
        func p(_ value: Int) -> String { plain.string(from: NSNumber(value: value))! }
        func z(_ value: Int) -> String { padded.string(from: NSNumber(value: value))! }

        let components: [String]
        if brief {
            components = hours > 0 ? [p(hours), z(minutes)] : [p(minutes), z(seconds)]
        } else {
            components = hours > 0 ? [p(hours), z(minutes), z(seconds)] : [p(minutes), z(seconds)]
        }
        return "\u{2066}\(components.joined(separator: ":"))\u{2069}"
    }

    static func decimal(_ value: Double, _ fractionDigits: Int, _ system: NumberSystem) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: system.localeIdentifier)
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
