//
//  Calendar+Local.swift
//  ThawabForGod
//

import Foundation

nonisolated extension Calendar {
    /// A Gregorian calendar in the device's own time zone.
    ///
    /// Not `Calendar.current`, and the difference is not cosmetic: a device set to the Islamic
    /// calendar answers `component(.day, from:)` in Hijri, so anything computing a *civil* day
    /// boundary from `current` silently gets a different one. `PrayerTimeEngine` builds this same
    /// calendar by hand for exactly that reason; this is that reasoning, named once.
    ///
    /// `autoupdatingCurrent` for the zone, so a device that crosses one follows it.
    static var gregorianLocal: Calendar {
        gregorian(in: .autoupdatingCurrent)
    }

    /// The same calendar in a given zone: the place's, when prayer times are computed for a city
    /// whose civil day is not the device's (PLAN D6).
    static func gregorian(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// The start of the civil day after the one holding `date` — its midnight, in this calendar's
    /// zone. Worked out once by a screen that turns over at midnight, so its per-second check is a
    /// comparison of two dates rather than a calendar built and asked every time.
    func endOfDay(containing date: Date) -> Date {
        dateInterval(of: .day, for: date)?.end
            ?? self.date(byAdding: .day, value: 1, to: startOfDay(for: date))
            ?? startOfDay(for: date).addingTimeInterval(86_400)
    }
}
