//
//  OfflineCity.swift
//  ThawabForGod
//

import Foundation

/// A city the reader can pick when the device will not, or cannot, say where it is: no location
/// permission, or no network for a map. One row of `offline-cities.json` (D5).
///
/// Bundled rather than looked up, because naming a place from a search needs the network and no
/// core feature here may. About two hundred rows: the capitals and million-plus cities of the OIC
/// states and the largest Muslim communities outside them. `Tools/CityBuilder` builds the file
/// from GeoNames and its README says which rows were chosen and corrected.
///
/// **The id is GeoNames' `geonameid`**, as a string. It is an upstream identity, so it names the
/// same city after any rebuild, which a position in the file or a slug made from a name would
/// not; that matters because a manual pick stores it (`ManualPlace.cityID`).
nonisolated struct OfflineCity: Identifiable, Equatable, Sendable, Decodable {
    let id: String
    let nameEN: String
    let nameAR: String
    /// ISO 3166-1 alpha-2, the same code `Locale.Region` uses.
    let country: String
    let latitude: Double
    let longitude: Double
    /// IANA, valid on this system (a test holds the whole file to that).
    let timeZoneID: String

    private enum CodingKeys: String, CodingKey {
        case id, nameEN, nameAR, country, timeZoneID
        case latitude = "lat"
        case longitude = "lon"
    }

    var coordinates: Coordinates {
        Coordinates(latitude: latitude, longitude: longitude)
    }

    /// The city's own zone. `nil` only if the system no longer knows the identifier.
    var timeZone: TimeZone? {
        TimeZone(identifier: timeZoneID)
    }

    /// The name in the reader's language. Only the two the app ships: these are names readers
    /// search for, so a translator's catalog is not the place for two hundred of them.
    func name(in language: AppLanguage) -> String {
        switch language {
        case .arabic: nameAR
        case .english: nameEN
        }
    }
}
