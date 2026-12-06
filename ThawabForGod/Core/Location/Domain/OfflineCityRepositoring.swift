//
//  OfflineCityRepositoring.swift
//  ThawabForGod
//

import Foundation

/// The bundled city list, read without a network.
///
/// Synchronous: the whole list is a few dozen kilobytes read once, so there is nothing to await
/// and a picker can filter it on every keystroke.
nonisolated protocol OfflineCityRepositoring: Sendable {
    /// Every city, most populous first.
    func allCities() -> [OfflineCity]

    /// The city with this id, or `nil` if this build's list does not have it. A stored
    /// `ManualPlace.cityID` from an older list can name a city that has since been dropped; the
    /// pick still works from its stored coordinates, it just stops being marked in the list.
    func city(id: String) -> OfflineCity?

    /// The cities whose English or Arabic name contains every word of `query`, most populous
    /// first. Case, accents and the Arabic spelling variants a reader types are ignored, so
    /// `montreal`, `اسكندرية` and `الإسكندرية` all find what they should. Empty for an empty query.
    func search(_ query: String) -> [OfflineCity]
}

nonisolated extension OfflineCityRepositoring {

    /// The cities of one country (ISO 3166-1 alpha-2), most populous first.
    func cities(in country: String) -> [OfflineCity] {
        allCities().filter { $0.country == country }
    }

    /// A short list to offer before the reader has searched: their region's largest cities, or
    /// the five the app offered before the list existed (Makkah, Madinah, Cairo, Alexandria,
    /// Riyadh) for a region the list has none of.
    func suggestions(for locale: Locale, limit: Int = 6) -> [OfflineCity] {
        if let region = locale.region?.identifier {
            let local = cities(in: region)
            if !local.isEmpty { return Array(local.prefix(limit)) }
        }
        return OfflineCityIDs.fallbackSuggestions.compactMap(city(id:))
    }

    /// The city to select for a reader in `locale`'s region, if one is the obvious guess: Cairo in
    /// Egypt, Makkah in Saudi Arabia, otherwise none. A guess that is wrong for most readers in a
    /// country is worse than an empty selection, which is why a region's capital is not enough.
    func preselected(for locale: Locale) -> OfflineCity? {
        switch locale.region?.identifier {
        case "EG": city(id: OfflineCityIDs.cairo)
        case "SA": city(id: OfflineCityIDs.makkah)
        default: nil
        }
    }
}

/// GeoNames ids the app names on purpose. A test checks each is in the bundled list.
nonisolated enum OfflineCityIDs {
    static let makkah = "104515"
    static let madinah = "109223"
    static let cairo = "360630"
    static let alexandria = "361058"
    static let riyadh = "108410"

    static let fallbackSuggestions = [makkah, madinah, cairo, alexandria, riyadh]
}
