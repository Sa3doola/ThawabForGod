//
//  Coordinates.swift
//  ThawabForGod
//

import Foundation

/// A point on the globe, in degrees. Deliberately not `CLLocationCoordinate2D`: Domain does
/// not import CoreLocation, and prayer times are computed from plain numbers.
nonisolated struct Coordinates: Equatable, Sendable {
    let latitude: Double
    let longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    /// The Kaaba. Used as the app's placeholder location until the location slice lands, and
    /// as the fixed point every Qibla bearing is measured towards.
    static let makkah = Coordinates(latitude: 21.4225241, longitude: 39.8261818)
}

// MARK: - Same place

nonisolated extension Coordinates {
    /// How far apart two readings can be and still be the same place, in metres.
    ///
    /// A kilometre because that is the accuracy `CoreLocationService` asks for: two fixes taken a
    /// minute apart on the same chair can land several hundred metres apart, and anything inside
    /// the accuracy asked for is noise rather than news. It is also below anything a reader could
    /// see — a kilometre east or west moves the prayer times by two seconds at the equator and a
    /// few more towards the poles, and they are shown to the minute.
    ///
    /// It agrees with `CoreLocationPlaceNameResolver`, whose cache is keyed to three decimals
    /// (about a hundred metres): that is finer than this radius, so a move that counts as one
    /// here can never be answered from the cache with the old point's name.
    static let samePlaceRadius: Double = 1_000

    /// Whether `other` is within `samePlaceRadius` of this point — the one rule for "has the
    /// reader moved?", so the screen's times and the name over them cannot disagree about it.
    func isSamePlace(as other: Coordinates) -> Bool {
        sphericalDistance(to: other) < Self.samePlaceRadius
    }

    /// The great-circle distance to `other`, in metres.
    ///
    /// Haversine on a sphere of the Earth's mean radius. Its error against the ellipsoid is under
    /// half a percent, which is nothing against a threshold that is itself a round kilometre, and
    /// it keeps CoreLocation — and its `CLLocation.distance(from:)` — out of Domain.
    private func sphericalDistance(to other: Coordinates) -> Double {
        let earthRadius = 6_371_008.8
        let lat1 = latitude * .pi / 180
        let lat2 = other.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (other.longitude - longitude) * .pi / 180

        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadius * asin(min(1, sqrt(a)))
    }
}
