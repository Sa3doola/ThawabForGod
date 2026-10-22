//
//  OfflineCity.swift
//  ThawabForGod
//

import Foundation

/// The cities the location step offers when the reader will not, or cannot, share a position
/// (plan D7). Bundled rather than looked up: naming a city from a search needs the network, and
/// no core feature here may.
///
/// Five, because those are where this app's readers mostly are. Anyone else picks *Other* and
/// types coordinates, as before. Each coordinate is the city's central mosque or civic centre —
/// close enough that a prayer time computed from it is the city's — taken from the cities'
/// published coordinates and checked against each other for plausibility (Makkah and Madinah
/// are the Haram and the Prophet's Mosque).
nonisolated enum OfflineCity: String, CaseIterable, Identifiable, Sendable {
    case cairo
    case alexandria
    case makkah
    case madinah
    case riyadh

    var id: String { rawValue }

    var nameKey: L10nKey {
        switch self {
        case .cairo: .cityCairo
        case .alexandria: .cityAlexandria
        case .makkah: .cityMakkah
        case .madinah: .cityMadinah
        case .riyadh: .cityRiyadh
        }
    }

    var coordinates: Coordinates {
        switch self {
        case .cairo: Coordinates(latitude: 30.0444, longitude: 31.2357)
        case .alexandria: Coordinates(latitude: 31.2001, longitude: 29.9187)
        case .makkah: Coordinates(latitude: 21.4225, longitude: 39.8262)
        case .madinah: Coordinates(latitude: 24.4672, longitude: 39.6112)
        case .riyadh: Coordinates(latitude: 24.7136, longitude: 46.6753)
        }
    }

    /// The city to preselect for a reader in `locale`'s region, if one of the five is the obvious
    /// guess: Cairo in Egypt, Makkah in Saudi Arabia, otherwise none — a guess that is wrong for
    /// most readers in a country is worse than an empty selection.
    static func preselected(for locale: Locale = .autoupdatingCurrent) -> OfflineCity? {
        switch locale.region?.identifier {
        case "EG": .cairo
        case "SA": .makkah
        default: nil
        }
    }
}
