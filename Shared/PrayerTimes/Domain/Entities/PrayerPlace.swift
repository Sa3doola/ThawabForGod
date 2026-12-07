//
//  PrayerPlace.swift
//  ThawabForGod
//

import Foundation

/// The place prayer times are computed for, once the reader's `PrayerLocation` choice has been
/// resolved: the one value Home, the reminders and the widget all read, so that they cannot
/// disagree about where the reader is.
///
/// It carries a time zone because a place has one (D6): a city picked on the other side of the
/// world has its own civil day and its own clock. Home, the widget, the menu bar and the
/// reminders compute the day and state the times in it; the instants themselves are absolute.
nonisolated struct PrayerPlace: Equatable, Sendable {
    let coordinates: Coordinates

    /// The place's zone for a manual pick that knows it, and the device's otherwise.
    let timeZone: TimeZone

    /// The manual pick's name. Always `nil` for an automatic place, whose name is a reverse
    /// geocode the app looks up rather than a value it stores.
    let name: String?

    /// Whether this place was picked by hand, which is what tells a consumer that a live fix
    /// must not replace it.
    let isManual: Bool
}
