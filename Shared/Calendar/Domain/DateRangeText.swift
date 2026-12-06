//
//  DateRangeText.swift
//  ThawabForGod
//

import Foundation

/// A span of days as one line of text: `6 July – 4 August 2026`, `16 Rajab – 14 Shaban 1447`.
///
/// What the month screen's header says about the *other* calendar. Each endpoint is written out
/// in full, and the month or year is said once when both ends share it:
///
/// | Ends share | Result |
/// |---|---|
/// | month and year | `1 – 31 March 2026` |
/// | year | `6 July – 4 August 2026` |
/// | nothing | `20 December 2026 – 18 January 2027` |
///
/// **A composition, for the reason `HijriDateText` is one.** A `DateIntervalFormatter` would tie
/// the digits to the language, and this app keeps them apart. So the caller supplies the two
/// lookups, which also lets a widget use it without a `LocalizationManager`.
///
/// **Each endpoint is wrapped in a first-strong isolate.** The endpoints mix words and digits,
/// and without isolation the bidi algorithm is free to let a number at the edge of one endpoint
/// attach to its neighbour: `6 July – 4 August` could read with the `4` stuck to `July`.
/// Isolated, each end lays itself out in its own direction, and the pair is ordered by the
/// paragraph's direction: left to right in English, right to left in Arabic.
nonisolated enum DateRangeText {

    /// One endpoint, broken into the parts the range is assembled from.
    struct Endpoint: Equatable, Sendable {
        let day: Int
        let month: Int
        let year: Int
        /// The month as it should be read, already localised.
        let monthName: String
    }

    /// FIRST STRONG ISOLATE.
    static let isolateStart = "\u{2068}"
    /// POP DIRECTIONAL ISOLATE.
    static let isolateEnd = "\u{2069}"

    /// The range between two endpoints.
    ///
    /// - Parameter number: renders an integer in the reader's digits. `grouped` is passed as
    ///   `false` for years, which name a year rather than count anything.
    static func string(
        from first: Endpoint,
        to last: Endpoint,
        number: (Int, Bool) -> String
    ) -> String {
        func day(_ endpoint: Endpoint) -> String { number(endpoint.day, true) }
        func year(_ endpoint: Endpoint) -> String { number(endpoint.year, false) }

        let start: String
        let end: String

        if first.year == last.year, first.month == last.month {
            start = day(first)
            end = "\(day(last)) \(last.monthName) \(year(last))"
        } else if first.year == last.year {
            start = "\(day(first)) \(first.monthName)"
            end = "\(day(last)) \(last.monthName) \(year(last))"
        } else {
            start = "\(day(first)) \(first.monthName) \(year(first))"
            end = "\(day(last)) \(last.monthName) \(year(last))"
        }

        return "\(isolated(start)) – \(isolated(end))"
    }

    /// The range between two Gregorian days.
    ///
    /// - Parameters:
    ///   - calendar: a Gregorian calendar in the zone the days were counted in.
    ///   - monthName: the localised name of the month a date falls in.
    static func gregorian(
        from first: Date,
        to last: Date,
        calendar: Calendar,
        monthName: (Date) -> String,
        number: (Int, Bool) -> String
    ) -> String {
        string(
            from: endpoint(first, calendar: calendar, monthName: monthName),
            to: endpoint(last, calendar: calendar, monthName: monthName),
            number: number
        )
    }

    /// The range between two Hijri dates.
    ///
    /// - Parameter localized: resolves a month's `L10nKey`, as for `HijriDateText`.
    static func hijri(
        from first: HijriDate,
        to last: HijriDate,
        localized: (L10nKey) -> String,
        number: (Int, Bool) -> String
    ) -> String {
        string(
            from: endpoint(first, localized: localized),
            to: endpoint(last, localized: localized),
            number: number
        )
    }

    private static func endpoint(
        _ date: Date,
        calendar: Calendar,
        monthName: (Date) -> String
    ) -> Endpoint {
        let parts = calendar.dateComponents([.day, .month, .year], from: date)
        return Endpoint(
            day: parts.day ?? 1,
            month: parts.month ?? 1,
            year: parts.year ?? 1,
            monthName: monthName(date)
        )
    }

    private static func endpoint(_ date: HijriDate, localized: (L10nKey) -> String) -> Endpoint {
        Endpoint(
            day: date.day,
            month: date.month.rawValue,
            year: date.year,
            monthName: localized(date.month.labelKey)
        )
    }

    private static func isolated(_ string: String) -> String {
        "\(isolateStart)\(string)\(isolateEnd)"
    }
}
