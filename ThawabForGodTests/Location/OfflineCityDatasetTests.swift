//
//  OfflineCityDatasetTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// `offline-cities.json` as bundled: the checks `Tools/CityBuilder` runs before writing it, run
/// again on what actually shipped, plus what the app asks of it.
///
/// Everything here reads the app bundle and nothing else, which is the "works offline" claim:
/// there is no network anywhere on this path to fail.
struct OfflineCityDatasetTests {

    private let repository = BundledOfflineCityRepository()
    private var cities: [OfflineCity] { repository.allCities() }

    // MARK: The file

    /// Decodes, and is the size the plan asked for. An empty list is what a missing or broken
    /// file degrades to, so this is also the test that the file is in the bundle.
    @Test func theBundledFileDecodes() {
        #expect((150...250).contains(cities.count), "\(cities.count) cities")
    }

    @Test func idsAreUnique() {
        let ids = cities.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyZoneIsOneThisSystemKnows() {
        for city in cities {
            #expect(city.timeZone != nil, "\(city.id) \(city.nameEN): \(city.timeZoneID)")
        }
    }

    @Test func everyCoordinateIsInRange() {
        for city in cities {
            #expect((-90...90).contains(city.latitude), "\(city.id) \(city.nameEN)")
            #expect((-180...180).contains(city.longitude), "\(city.id) \(city.nameEN)")
        }
    }

    @Test func everyCityHasBothNames() {
        for city in cities {
            #expect(!city.nameEN.trimmingCharacters(in: .whitespaces).isEmpty, "\(city.id)")
            #expect(!city.nameAR.trimmingCharacters(in: .whitespaces).isEmpty, "\(city.id)")
        }
    }

    /// The mechanical half of checking the Arabic: Arabic script only, with none of the Persian
    /// and Urdu letters GeoNames sometimes files under `ar` (ی, ک, گ, پ, چ, ژ) and no vowel marks
    /// beyond the one shadda that tells عمّان from عُمان.
    @Test func arabicNamesAreArabic() {
        let persian: Set<Unicode.Scalar> = ["\u{06CC}", "\u{06A9}", "\u{06AF}", "\u{067E}", "\u{0686}", "\u{0698}"]
        let vowelMarks = Set((0x064B...0x0650).compactMap { Unicode.Scalar(UInt32($0)) }).union(["\u{0652}"])

        for city in cities {
            let scalars = city.nameAR.unicodeScalars
            #expect(!scalars.contains { persian.contains($0) }, "\(city.id) \(city.nameAR)")
            #expect(!scalars.contains { vowelMarks.contains($0) }, "\(city.id) \(city.nameAR)")
            #expect(
                !scalars.contains { CharacterSet.letters.contains($0) && $0.value < 0x0600 },
                "\(city.id) \(city.nameAR) has a Latin letter"
            )
        }
    }

    /// The order is the meaning: a country's cities are offered largest first.
    @Test func aCountrysCitiesComeLargestFirst() {
        #expect(repository.cities(in: "EG").first?.id == OfflineCityIDs.cairo)
        #expect(repository.cities(in: "GB").first?.nameEN == "London")
    }

    // MARK: Lookup

    @Test func everyCityTheAppNamesIsInTheList() throws {
        let named = [OfflineCityIDs.makkah, OfflineCityIDs.madinah, OfflineCityIDs.cairo,
                     OfflineCityIDs.alexandria, OfflineCityIDs.riyadh]
        for id in named {
            #expect(repository.city(id: id) != nil, "\(id)")
        }

        let makkah = try #require(repository.city(id: OfflineCityIDs.makkah))
        #expect(makkah.nameEN == "Makkah")
        #expect(makkah.nameAR == "مكة المكرمة")
        #expect(makkah.timeZoneID == "Asia/Riyadh")
        // Within a kilometre of the Haram, which is where the app's own Makkah sits.
        #expect(abs(makkah.latitude - Coordinates.makkah.latitude) < 0.01)
        #expect(abs(makkah.longitude - Coordinates.makkah.longitude) < 0.01)
    }

    @Test func anUnknownIDIsNoCity() {
        #expect(repository.city(id: "not-a-city") == nil)
    }

    @Test func aCityIsNamedInEitherLanguage() throws {
        let cairo = try #require(repository.city(id: OfflineCityIDs.cairo))
        #expect(cairo.name(in: .english) == "Cairo")
        #expect(cairo.name(in: .arabic) == "القاهرة")
    }

    // MARK: Search

    @Test(arguments: [
        ("cairo", OfflineCityIDs.cairo),
        ("CAIRO", OfflineCityIDs.cairo),
        ("القاهرة", OfflineCityIDs.cairo),
        // Without the article, and with a bare alef for the hamza.
        ("اسكندرية", OfflineCityIDs.alexandria),
        ("الإسكندرية", OfflineCityIDs.alexandria),
        // Ta marbuta typed as ha.
        ("مكه", OfflineCityIDs.makkah),
        ("madinah", OfflineCityIDs.madinah),
    ])
    func searchFindsTheCity(query: String, id: String) {
        #expect(repository.search(query).contains { $0.id == id }, "\(query)")
    }

    /// Accents and the shadda are ignored on both sides.
    @Test func searchIgnoresAccentsAndVowelMarks() {
        #expect(repository.search("montreal").contains { $0.nameEN == "Montreal" || $0.nameEN == "Montréal" })
        #expect(repository.search("عمان").contains { $0.nameEN == "Amman" })
    }

    /// Every word has to match, so a second word narrows rather than widens.
    @Test func everyWordOfTheQueryMustMatch() {
        let results = repository.search("new york")
        #expect(results.map(\.nameEN) == ["New York"])
    }

    @Test func anEmptyQueryFindsNothing() {
        #expect(repository.search("").isEmpty)
        #expect(repository.search("  ").isEmpty)
    }

    // MARK: Onboarding's choices

    @Test(arguments: [
        ("ar_EG", Optional(OfflineCityIDs.cairo)),
        ("en_SA", Optional(OfflineCityIDs.makkah)),
        ("en_GB", nil),
        ("ar_AE", nil),
    ])
    func theRegionPreselectsACity(identifier: String, expected: String?) {
        #expect(repository.preselected(for: Locale(identifier: identifier))?.id == expected)
    }

    /// A region in the list gets its own largest cities; one that is not gets the app's five.
    @Test func suggestionsAreTheRegionsOrTheOriginalFive() {
        let egypt = repository.suggestions(for: Locale(identifier: "ar_EG"))
        #expect(egypt.allSatisfy { $0.country == "EG" })
        #expect(egypt.contains { $0.id == OfflineCityIDs.alexandria })

        let saudi = repository.suggestions(for: Locale(identifier: "en_SA"))
        #expect(saudi.contains { $0.id == OfflineCityIDs.makkah })
        #expect(saudi.count <= 6)

        let elsewhere = repository.suggestions(for: Locale(identifier: "is_IS"))
        #expect(elsewhere.map(\.id) == OfflineCityIDs.fallbackSuggestions)
    }

    /// A missing file degrades to an empty list rather than a crash.
    @Test func aBundleWithoutTheFileGivesNoCities() {
        let repository = BundledOfflineCityRepository(bundle: Bundle(for: BundleMarker.self))
        #expect(repository.allCities().isEmpty)
        #expect(repository.search("cairo").isEmpty)
    }
}

/// Finds the test bundle, which does not carry `offline-cities.json`.
private final class BundleMarker {}

// MARK: - Sources

/// CC BY 4.0 asks for the source, the licence and a note of changes; the Sources row is all three.
struct OfflineCityAttributionTests {

    @Test func geoNamesIsCreditedUnderCCBY4() throws {
        let row = try #require(AttributionSource.all.first { $0.id == "cities" })
        #expect(row.licenceKey == .licenceCCBY4)
        #expect(row.noteKey == .sourceCitiesNote)
        #expect(row.url?.host() == "www.geonames.org")
    }
}
