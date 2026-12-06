//
//  PrayerMonth.swift
//  ThawabForGod
//

import Foundation

/// Which calendar a month of prayer times is counted in.
nonisolated enum PrayerMonthCalendar: String, CaseIterable, Sendable {
    case hijri
    case gregorian
}

/// A Gregorian month, as a value: a year and a month number, 1…12.
///
/// The counterpart of `HijriMonthKey`, so the two calendars can be stepped through the same way.
nonisolated struct GregorianMonthKey: Hashable, Comparable, Sendable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }

    var next: Self {
        month == 12 ? Self(year: year + 1, month: 1) : Self(year: year, month: month + 1)
    }

    var previous: Self {
        month == 1 ? Self(year: year - 1, month: 12) : Self(year: year, month: month - 1)
    }
}

/// The month being shown, in whichever calendar it is shown in.
nonisolated enum PrayerMonthKind: Hashable, Sendable {
    case hijri(HijriMonthKey)
    case gregorian(GregorianMonthKey)

    var calendar: PrayerMonthCalendar {
        switch self {
        case .hijri: .hijri
        case .gregorian: .gregorian
        }
    }
}

/// One row of the month: a civil day, its Hijri date, and its times.
nonisolated struct PrayerMonthDay: Equatable, Sendable, Identifiable {
    /// The start of the local civil day the row is for.
    let date: Date

    /// The same day in the Hijri calendar, with the user's day offset applied.
    let hijri: HijriDate

    /// The day's times, or `nil` where they cannot be computed, which is the polar case. A row
    /// with no times is still a row: the month keeps its shape, and the reader sees which days
    /// are missing rather than a list that silently skips them.
    let schedule: PrayerSchedule?

    var id: Date { date }
}

/// A month of prayer times, one row per civil day, in order.
nonisolated struct PrayerMonth: Equatable, Sendable {

    /// The first and last day of the month, counted in the *other* calendar. This is what the
    /// screen's header shows: a Hijri month is labelled with the Gregorian dates it runs between,
    /// and the other way round.
    enum OtherCalendarRange: Equatable, Sendable {
        case gregorian(first: Date, last: Date)
        case hijri(first: HijriDate, last: HijriDate)
    }

    let kind: PrayerMonthKind

    /// Never empty, which the initializer guarantees.
    let days: [PrayerMonthDay]

    let otherCalendarRange: OtherCalendarRange

    /// `nil` for no days: a month with no rows is not a month, and the header would have no
    /// endpoints to show.
    init?(kind: PrayerMonthKind, days: [PrayerMonthDay]) {
        guard let first = days.first, let last = days.last else { return nil }

        self.kind = kind
        self.days = days

        switch kind {
        case .hijri:
            otherCalendarRange = .gregorian(first: first.date, last: last.date)
        case .gregorian:
            otherCalendarRange = .hijri(first: first.hijri, last: last.hijri)
        }
    }

    /// Whether the month has a row for the civil day containing `date`.
    func contains(_ date: Date, calendar: Calendar) -> Bool {
        days.contains { calendar.isDate($0.date, inSameDayAs: date) }
    }
}
