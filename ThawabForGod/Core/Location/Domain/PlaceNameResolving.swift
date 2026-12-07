//
//  PlaceNameResolving.swift
//  ThawabForGod
//

import Foundation

/// Turns a point on the globe into the name of the place it is in.
///
/// **The one part of the location story that needs the network**, and therefore the one part
/// nothing may depend on. Coordinates come from GPS and work with the radio off; a *city name*
/// is reverse geocoding, which is a request to a server. The architecture plan calls the name
/// cosmetic and says never to block on it, so this protocol is shaped to make blocking awkward:
/// it returns an optional rather than throwing, because "no name" is an ordinary Tuesday and not
/// an error anybody can act on.
///
/// It lives beside `LocationService` rather than inside it deliberately. That protocol's own
/// documentation rules place names out of scope precisely so the offline promise is legible in
/// its signature, and folding them back in would blur exactly the line worth keeping.
nonisolated protocol PlaceNameResolving: Sendable {
    /// The best available name for a point — a city, or the widest thing that is still true —
    /// or `nil` if there is no network, no answer, or nothing named there.
    func placeName(for coordinates: Coordinates) async -> String?

    /// A point picked on the map, named as a *city* and with its time zone (PLAN D6, T11), or
    /// `nil` if nothing answered.
    ///
    /// A different question from `placeName(for:)`. Home's label names where the reader is
    /// standing, as narrowly as is still recognisable; a pick is a place prayer times will be
    /// computed for and captioned with ("Cairo time"), so it wants the city. And it needs the
    /// zone, which is what makes a distant pick show that place's day and clock.
    func resolvedPlace(for coordinates: Coordinates) async -> ResolvedPlace?
}

nonisolated extension PlaceNameResolving {
    /// The name alone, for a resolver that knows no zones. `CoreLocationPlaceNameResolver`
    /// replaces it with the placemark's own.
    func resolvedPlace(for coordinates: Coordinates) async -> ResolvedPlace? {
        await placeName(for: coordinates).map { ResolvedPlace(name: $0, timeZoneID: nil) }
    }
}

/// What a resolver could say about a picked point. Either half may be missing: a placemark at sea
/// has a zone and no city, and a resolver may know names but not zones.
nonisolated struct ResolvedPlace: Equatable, Sendable {
    let name: String?
    /// IANA.
    let timeZoneID: String?
}
