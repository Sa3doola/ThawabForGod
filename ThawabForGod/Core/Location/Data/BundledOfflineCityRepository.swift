//
//  BundledOfflineCityRepository.swift
//  ThawabForGod
//

import ArabicText
import Foundation

/// `offline-cities.json`, decoded once and held in memory.
///
/// A missing or unreadable file gives an **empty** list rather than a crash: the picker then
/// offers typed coordinates alone, and `OfflineCityDatasetTests` is what stops such a build from
/// getting that far.
nonisolated final class BundledOfflineCityRepository: OfflineCityRepositoring {

    static let resourceName = "offline-cities"

    private let cities: [OfflineCity]
    private let byID: [String: OfflineCity]
    /// Each city's two names folded once, in list order, so a search is a scan of short strings.
    private let searchKeys: [(city: OfflineCity, folded: String)]

    init(bundle: Bundle = .main) {
        let cities = bundle.url(forResource: Self.resourceName, withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([OfflineCity].self, from: $0) }
            ?? []

        self.cities = cities
        self.byID = Dictionary(cities.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.searchKeys = cities.map { city in
            (city, Self.fold(city.nameEN) + " " + Self.fold(city.nameAR))
        }
    }

    func allCities() -> [OfflineCity] { cities }

    func city(id: String) -> OfflineCity? { byID[id] }

    func search(_ query: String) -> [OfflineCity] {
        let words = Self.fold(query).split(separator: " ")
        guard !words.isEmpty else { return [] }

        return searchKeys
            .filter { key in words.allSatisfy { key.folded.contains($0) } }
            .map(\.city)
    }

    /// One folding for both scripts. `ArabicNormalizer` is the rule the app's other searches
    /// use: it drops vowel marks and shadda (عمّان finds عمان) and folds the alef, ta marbuta and
    /// yeh variants. It keeps Latin letters as they are, so the Latin side is lower-cased and
    /// stripped of accents first (Montréal, montreal).
    ///
    /// The definite article is not dropped: "اسكندرية" still finds "الإسكندرية", because a
    /// match is a substring.
    private static func fold(_ text: String) -> String {
        let latin = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return ArabicNormalizer.normalize(latin)
    }
}
