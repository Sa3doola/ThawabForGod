//
//  PrayerLocation.swift
//  ThawabForGod
//

import Foundation

/// Where the reader asked prayer times to be computed for: wherever the device is, or a place
/// they picked.
///
/// A **choice**, not a position. The position it leads to is `PrayerPlace`, resolved by
/// `SettingsStore.prayerPlace`; this is what the Prayer Settings sheet edits and what the store
/// keeps.
nonisolated enum PrayerLocation: Equatable, Sendable {
    /// Follow the device: a live fix where the app may take one, the last fix it took otherwise,
    /// and onboarding's answer behind that. Unset means this.
    case automatic

    /// A place the reader picked from the city list or on the map. Nothing overrides it: a live
    /// fix that arrives while it is set is ignored, because the reader who chose a city did so
    /// precisely because the device's own position is not the one they want.
    case manual(ManualPlace)
}

/// A place picked by hand.
///
/// Stored in its own `manual*` keys, **never** in onboarding's `latitude`/`longitude`: those are
/// the first-run answer and the fallback when the device cannot say where it is, and a manual
/// pick that wrote over them would survive a Restore it should not survive (D1).
nonisolated struct ManualPlace: Equatable, Sendable {
    let coordinates: Coordinates

    /// What to call it on screen. `nil` when nothing could name the point, such as a map pick
    /// whose reverse geocode failed. Home then names it the way it names an automatic fix.
    let name: String?

    /// The id of the bundled city it came from, so the list can mark it as selected. `nil` for a
    /// map pick.
    let cityID: String?

    /// The place's own IANA time zone, as the dataset or the placemark gave it. `nil` when
    /// neither could say, and the device's zone stands in.
    let timeZoneID: String?

    init(coordinates: Coordinates, name: String? = nil, cityID: String? = nil, timeZoneID: String? = nil) {
        self.coordinates = coordinates
        self.name = name
        self.cityID = cityID
        self.timeZoneID = timeZoneID
    }

    /// The zone `timeZoneID` names, or `nil` if it names none this system knows.
    var timeZone: TimeZone? {
        timeZoneID.flatMap(TimeZone.init(identifier:))
    }
}
