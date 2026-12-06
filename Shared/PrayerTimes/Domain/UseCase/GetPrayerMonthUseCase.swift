//
//  GetPrayerMonthUseCase.swift
//  ThawabForGod
//

import Foundation

/// A month of prayer times, and how to move between months: forward, back, and across to the
/// other calendar.
///
/// **The days of a Hijri month come from `HijriCalendarServicing`, never from arithmetic here.**
/// That service already applies the user's day offset and knows each month's length (29 or 30,
/// from the Umm al-Qura table), so a month on this screen cannot disagree with the Islamic
/// calendar screen about where it begins.
///
/// **Every civil day is counted in one Gregorian calendar in one time zone**, the one passed in,
/// never `Calendar.current`: a device set to the Islamic calendar would hand back Hijri
/// components, the trap `PrayerTimeEngine` documents. The Hijri services must be built for the
/// same zone, or a row's Hijri label and its times would describe different days.
///
/// Navigation stays inside the years the Hijri calendar supports, in both calendars, so that
/// toggling from any reachable month always lands on another reachable month.
nonisolated struct GetPrayerMonthUseCase: Sendable {
    private let repository: any PrayerTimeRepositoring
    private let hijriCalendar: any HijriCalendarServicing
    private let hijriDates: any HijriDateServicing
    private let calendar: Calendar

    init(
        repository: any PrayerTimeRepositoring,
        hijriCalendar: any HijriCalendarServicing,
        hijriDates: any HijriDateServicing,
        timeZone: TimeZone = .autoupdatingCurrent
    ) {
        self.repository = repository
        self.hijriCalendar = hijriCalendar
        self.hijriDates = hijriDates

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    // MARK: Building a month

    /// The month's rows, or `nil` if the month is outside the supported years.
    ///
    /// A day whose times cannot be computed gets a row with no schedule rather than no row.
    func month(
        _ kind: PrayerMonthKind,
        coordinates: Coordinates,
        config: CalculationConfig
    ) -> PrayerMonth? {
        guard isSupported(kind) else { return nil }

        let days = civilDays(of: kind).map { day in
            PrayerMonthDay(
                date: day,
                hijri: hijriDates.hijriComponents(for: day),
                schedule: try? repository.schedule(for: coordinates, date: day, config: config)
            )
        }

        return PrayerMonth(kind: kind, days: days)
    }

    // MARK: Moving between months

    /// The month of `calendar` that contains `date`.
    func kind(_ calendar: PrayerMonthCalendar, containing date: Date) -> PrayerMonthKind {
        switch calendar {
        case .hijri:
            return .hijri(hijriCalendar.monthKey(containing: date))
        case .gregorian:
            let parts = self.calendar.dateComponents([.year, .month], from: date)
            return .gregorian(GregorianMonthKey(year: parts.year ?? 1, month: parts.month ?? 1))
        }
    }

    /// The month after `kind`, or `nil` at the end of the supported range.
    func next(_ kind: PrayerMonthKind) -> PrayerMonthKind? {
        let moved: PrayerMonthKind = switch kind {
        case .hijri(let key): .hijri(key.next)
        case .gregorian(let key): .gregorian(key.next)
        }
        return isSupported(moved) ? moved : nil
    }

    /// The month before `kind`, or `nil` at the start of the supported range.
    func previous(_ kind: PrayerMonthKind) -> PrayerMonthKind? {
        let moved: PrayerMonthKind = switch kind {
        case .hijri(let key): .hijri(key.previous)
        case .gregorian(let key): .gregorian(key.previous)
        }
        return isSupported(moved) ? moved : nil
    }

    /// The month in the other calendar that the reader most plausibly means.
    ///
    /// The anchor is **today** when today is in the month being shown: a reader looking at this
    /// month and switching calendars wants to keep their place, which is today. Otherwise it is
    /// the shown month's **first day**, because a month the reader has browsed to is read from
    /// its beginning. Either way the result is the month that contains the anchor, so it always
    /// overlaps the month being left.
    func toggled(_ kind: PrayerMonthKind, today: Date) -> PrayerMonthKind {
        let days = civilDays(of: kind)
        let isShowingToday = days.contains { calendar.isDate($0, inSameDayAs: today) }
        let anchor = isShowingToday ? today : (days.first ?? today)

        let other: PrayerMonthCalendar = kind.calendar == .hijri ? .gregorian : .hijri
        return self.kind(other, containing: anchor)
    }

    // MARK: Rules

    /// Whether the month falls inside the Hijri years the calendar service can draw.
    ///
    /// A Gregorian month counts as supported only if both its first and last days do, which keeps
    /// every Gregorian month this screen offers convertible into a Hijri month it also offers.
    func isSupported(_ kind: PrayerMonthKind) -> Bool {
        let years = hijriCalendar.supportedYears

        switch kind {
        case .hijri(let key):
            return years.contains(key.year)
        case .gregorian:
            let days = civilDays(of: kind)
            guard let first = days.first, let last = days.last else { return false }
            return years.contains(hijriCalendar.monthKey(containing: first).year)
                && years.contains(hijriCalendar.monthKey(containing: last).year)
        }
    }

    /// The start of every civil day in the month, in order.
    private func civilDays(of kind: PrayerMonthKind) -> [Date] {
        switch kind {
        case .hijri(let key):
            // The leading blanks are a grid concern, so any first weekday will do here.
            let grid = hijriCalendar.monthGrid(for: key, firstWeekday: 1)
            return grid?.days.map { calendar.startOfDay(for: $0.gregorian) } ?? []

        case .gregorian(let key):
            guard let first = calendar.date(from: DateComponents(year: key.year, month: key.month, day: 1)),
                  let length = calendar.range(of: .day, in: .month, for: first)?.count else {
                return []
            }
            // Stepped by calendar day rather than by 24 hours, so the month that contains a
            // daylight-saving change still has one row per civil day, each at its midnight.
            return (0..<length).compactMap {
                calendar.date(byAdding: .day, value: $0, to: first).map(calendar.startOfDay(for:))
            }
        }
    }
}
