//
//  LocationPickerViewModel.swift
//  ThawabForGod
//

import Foundation
import Observation

/// The Prayer Settings sheet's location picker (PLAN §3.2, T11): which way of choosing a place to
/// offer, and what each choice writes.
///
/// **Two ways to choose, and the device decides which.** With location access and a network the
/// reader gets the map and "Use current location"; without either they get the bundled city list,
/// which needs neither. The choice is *computed*, never stored: `authorization` and `isOnline` read
/// straight through to the services, both of which are observable, so the picker swaps the moment
/// the reader grants access in the Settings app or the radio drops, with no event to miss.
///
/// **It writes the draft and nothing else.** Every choice goes through
/// `PrayerSettingsViewModel.select(location:)`, so nothing reaches the store until Done, and a
/// swap between the map and the list leaves whatever was chosen in place. Permission prompts are
/// the exception, as §3.2 says: they are system state, and the sheet cannot hold them back.
@Observable
@MainActor
final class LocationPickerViewModel {

    enum Mode: Equatable, Sendable {
        /// The map, with "Use current location": access granted and a network to draw tiles.
        case map
        /// The bundled cities: no access, or no network.
        case list
    }

    // MARK: What the device allows

    var mode: Mode {
        authorization == .authorized && isOnline ? .map : .list
    }

    var authorization: LocationAuthorization { locationService.authorization }

    var isOnline: Bool { reachability.isOnline }

    // MARK: What the draft says

    var location: PrayerLocation { settings.draft.location }

    /// The automatic choice with access refused: it keeps working from the last known position,
    /// and the reader should know that is what they are looking at (§3.2).
    var showsDeniedWarning: Bool {
        authorization == .denied && location == .automatic
    }

    /// The bundled city the draft names, so the list can mark it. `nil` for automatic or a map pick.
    var selectedCityID: String? {
        guard case .manual(let place) = location else { return nil }
        return place.cityID
    }

    /// The point a manual draft stands on, for the map's pin.
    var pickedPlace: ManualPlace? {
        guard case .manual(let place) = location else { return nil }
        return place
    }

    /// A map pick whose name and zone are still being looked up.
    private(set) var isResolving = false

    // MARK: The list

    var query = ""

    /// The search results, or the region's suggestions before anything is typed.
    var cities: [OfflineCity] {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? suggestions
            : cityRepository.search(query)
    }

    // MARK: Collaborators

    @ObservationIgnored private let settings: PrayerSettingsViewModel
    @ObservationIgnored private let locationService: any LocationService
    @ObservationIgnored private let reachability: any NetworkReachability
    @ObservationIgnored private let resolver: any PlaceNameResolving
    @ObservationIgnored private let cityRepository: any OfflineCityRepositoring
    @ObservationIgnored private let language: AppLanguage
    @ObservationIgnored private let suggestions: [OfflineCity]

    /// Bumped by every choice, so a map pick's lookup that finishes after the reader has moved on
    /// cannot write over what they chose next.
    @ObservationIgnored private var choiceGeneration = 0

    /// - Parameter language: the language a picked city's name is stored in. It is the name Home
    ///   shows, so it is the reader's language at the moment they pick.
    init(
        settings: PrayerSettingsViewModel,
        locationService: any LocationService,
        reachability: any NetworkReachability,
        resolver: any PlaceNameResolving,
        cities: any OfflineCityRepositoring,
        language: AppLanguage,
        locale: Locale = .current
    ) {
        self.settings = settings
        self.locationService = locationService
        self.reachability = reachability
        self.resolver = resolver
        self.cityRepository = cities
        self.language = language
        self.suggestions = cities.suggestions(for: locale)
    }

    // MARK: Revalidation

    /// The app came back to the foreground: the one moment the reader can have changed location
    /// access in the Settings app without the app being told yet. Reachability needs no call —
    /// its monitor publishes every change as it happens.
    func revalidate() {
        locationService.refreshAuthorization()
    }

    // MARK: Choices

    /// Asks for location access. Not drafted: the prompt is the system's (§3.2).
    func requestAuthorization() async {
        await locationService.requestWhenInUseAuthorization()
    }

    /// Follow the device.
    func useCurrentLocation() {
        choose(.automatic)
    }

    /// A city from the bundled list, with the dataset's zone (PLAN D6).
    func select(_ city: OfflineCity) {
        choose(
            .manual(
                ManualPlace(
                    coordinates: city.coordinates,
                    name: city.name(in: language),
                    cityID: city.id,
                    timeZoneID: city.timeZoneID
                )
            )
        )
    }

    /// A point tapped on the map.
    ///
    /// The point goes into the draft at once, so a Done tapped while the name is still being
    /// looked up keeps the pick rather than losing it. The name and the placemark's zone follow
    /// when the lookup answers, and only if the draft still holds this pick. Offline or with no
    /// answer the pick stays nameless, on the device's zone — which `ManualPlace` already treats
    /// as the fallback.
    func pick(_ coordinates: Coordinates) async {
        let place = ManualPlace(coordinates: coordinates)
        choose(.manual(place))

        let generation = choiceGeneration
        isResolving = true
        let resolved = await resolver.resolvedPlace(for: coordinates)

        guard generation == choiceGeneration else { return }
        isResolving = false

        guard let resolved, location == .manual(place) else { return }
        settings.select(
            location: .manual(
                ManualPlace(
                    coordinates: coordinates,
                    name: resolved.name,
                    timeZoneID: resolved.timeZoneID
                )
            )
        )
    }

    private func choose(_ location: PrayerLocation) {
        choiceGeneration += 1
        isResolving = false
        settings.select(location: location)
    }
}
