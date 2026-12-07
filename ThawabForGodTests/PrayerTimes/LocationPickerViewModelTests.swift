//
//  LocationPickerViewModelTests.swift
//  ThawabForGodTests
//

import Foundation
import Observation
import Testing
@testable import ThawabForGod

/// The location picker (PLAN §3.2, T11): which picker the device allows, that a change in either
/// input swaps it live with the draft kept, and that every choice is a draft edit only.
@MainActor
struct LocationPickerViewModelTests {

    // MARK: Harness

    private struct Harness {
        let store: RecordingSettingsStore
        let settings: PrayerSettingsViewModel
        let location: ObservableLocationService
        let reachability: ObservableReachability
        let resolver: GatedResolver
        let viewModel: LocationPickerViewModel
    }

    private let cities = BundledOfflineCityRepository()

    private func makeHarness(
        authorization: LocationAuthorization = .authorized,
        isOnline: Bool = true,
        resolved: ResolvedPlace? = nil,
        gated: Bool = false,
        language: AppLanguage = .english
    ) -> Harness {
        let store = RecordingSettingsStore()
        let repository = SettingsStorePrayerSettingsRepository(store: store)
        let settings = PrayerSettingsViewModel(
            repository: repository,
            apply: ApplyPrayerSettingsUseCase(
                repository: repository,
                calculation: CalculationSettings(config: store.effectiveCalculationConfig(), settingsStore: store),
                reminders: ReminderPreferences(settingsStore: store),
                reloadScreens: {},
                refresher: NoRefresher()
            )
        )
        let location = ObservableLocationService(authorization: authorization)
        let reachability = ObservableReachability(isOnline: isOnline)
        let resolver = GatedResolver(answer: resolved, gated: gated)

        return Harness(
            store: store,
            settings: settings,
            location: location,
            reachability: reachability,
            resolver: resolver,
            viewModel: LocationPickerViewModel(
                settings: settings,
                locationService: location,
                reachability: reachability,
                resolver: resolver,
                cities: cities,
                language: language,
                locale: Locale(identifier: "en_EG")
            )
        )
    }

    private var cairo: OfflineCity {
        get throws { try #require(cities.city(id: OfflineCityIDs.cairo)) }
    }

    private let mapPoint = Coordinates(latitude: 21.4225, longitude: 39.8262)

    // MARK: Which picker

    @Test func onlineAndAuthorizedOffersTheMap() {
        #expect(makeHarness(authorization: .authorized, isOnline: true).viewModel.mode == .map)
    }

    @Test(arguments: [
        (LocationAuthorization.authorized, false),
        (.denied, true),
        (.denied, false),
        (.notDetermined, true),
        (.notDetermined, false),
    ])
    func withoutAccessOrANetworkTheListIsOffered(authorization: LocationAuthorization, isOnline: Bool) {
        #expect(makeHarness(authorization: authorization, isOnline: isOnline).viewModel.mode == .list)
    }

    // MARK: Live swaps (§3.2 revalidation)

    @Test func deniedToAuthorizedSwapsToTheMapAndKeepsTheDraft() throws {
        let harness = makeHarness(authorization: .denied)
        let viewModel = harness.viewModel
        viewModel.select(try cairo)
        let chosen = viewModel.location
        #expect(viewModel.mode == .list)

        // The reader allowed access in the Settings app and came back.
        harness.location.systemAuthorization = .authorized
        viewModel.revalidate()

        #expect(viewModel.mode == .map)
        #expect(viewModel.location == chosen)
        #expect(viewModel.selectedCityID == OfflineCityIDs.cairo)
    }

    @Test func authorizedToDeniedSwapsToTheListAndKeepsAnAutomaticDraftWithAWarning() {
        let harness = makeHarness(authorization: .authorized)
        let viewModel = harness.viewModel
        #expect(viewModel.mode == .map)
        #expect(!viewModel.showsDeniedWarning)

        harness.location.systemAuthorization = .denied
        viewModel.revalidate()

        #expect(viewModel.mode == .list)
        // Still automatic: it falls back to the last known position rather than being switched
        // to a city nobody chose.
        #expect(viewModel.location == .automatic)
        #expect(viewModel.showsDeniedWarning)
    }

    @Test func aManualDraftShowsNoWarningWhenAccessIsLost() throws {
        let harness = makeHarness(authorization: .authorized)
        harness.viewModel.select(try cairo)

        harness.location.systemAuthorization = .denied
        harness.viewModel.revalidate()

        #expect(!harness.viewModel.showsDeniedWarning)
    }

    @Test func onlineToOfflineSwapsToTheListAndKeepsTheDraft() async {
        let harness = makeHarness(resolved: ResolvedPlace(name: "Makkah", timeZoneID: "Asia/Riyadh"))
        let viewModel = harness.viewModel
        await viewModel.pick(mapPoint)
        let picked = viewModel.location

        harness.reachability.isOnline = false

        #expect(viewModel.mode == .list)
        #expect(viewModel.location == picked)
    }

    /// The swap is live only if a view reading `mode` is told when either input changes. Both
    /// doubles are `@Observable`, as `CoreLocationService` and `ReachabilityMonitor` are.
    @Test func modeIsObservedThroughBothInputs() {
        let harness = makeHarness()

        let offline = ChangeFlag()
        withObservationTracking { _ = harness.viewModel.mode } onChange: { offline.set() }
        harness.reachability.isOnline = false
        #expect(offline.isSet)

        let denied = ChangeFlag()
        withObservationTracking { _ = harness.viewModel.mode } onChange: { denied.set() }
        harness.location.systemAuthorization = .denied
        harness.viewModel.revalidate()
        #expect(denied.isSet)
    }

    @Test func revalidatingRereadsAuthorization() {
        let harness = makeHarness()

        harness.viewModel.revalidate()

        #expect(harness.location.refreshCount == 1)
    }

    // MARK: Choices are draft-only

    @Test func aCityIsWrittenToTheDraftWithItsZoneAndNameInTheReadersLanguage() throws {
        let harness = makeHarness(isOnline: false, language: .arabic)
        let city = try cairo

        harness.viewModel.select(city)

        #expect(
            harness.settings.draft.location == .manual(
                ManualPlace(coordinates: city.coordinates, name: city.nameAR, cityID: city.id, timeZoneID: "Africa/Cairo")
            )
        )
        #expect(harness.store.writes.isEmpty)
        #expect(harness.settings.hasChanges)
    }

    @Test func aMapPickResolvesItsNameAndZone() async {
        let harness = makeHarness(resolved: ResolvedPlace(name: "Makkah", timeZoneID: "Asia/Riyadh"))

        await harness.viewModel.pick(mapPoint)

        #expect(
            harness.settings.draft.location == .manual(
                ManualPlace(coordinates: mapPoint, name: "Makkah", timeZoneID: "Asia/Riyadh")
            )
        )
        #expect(harness.viewModel.selectedCityID == nil)
        #expect(!harness.viewModel.isResolving)
        #expect(harness.store.writes.isEmpty)
    }

    @Test func aMapPickNobodyCanNameStaysOnTheDevicesZone() async {
        let harness = makeHarness(resolved: nil)

        await harness.viewModel.pick(mapPoint)

        guard case .manual(let place) = harness.settings.draft.location else {
            Issue.record("expected a manual pick")
            return
        }
        #expect(place.coordinates == mapPoint)
        #expect(place.name == nil)
        #expect(place.timeZone == nil)
    }

    /// The point is in the draft from the tap, so Done during the lookup keeps the pick.
    @Test func aMapPickIsInTheDraftBeforeItsLookupAnswers() async throws {
        let harness = makeHarness(resolved: ResolvedPlace(name: "Makkah", timeZoneID: "Asia/Riyadh"), gated: true)

        let pick = Task { await harness.viewModel.pick(mapPoint) }
        try await harness.resolver.waitUntilAsked()

        #expect(harness.settings.draft.location == .manual(ManualPlace(coordinates: mapPoint)))
        #expect(harness.viewModel.isResolving)

        harness.resolver.release()
        await pick.value
        #expect(!harness.viewModel.isResolving)
    }

    @Test func aLateLookupDoesNotOverwriteALaterChoice() async throws {
        let harness = makeHarness(resolved: ResolvedPlace(name: "Makkah", timeZoneID: "Asia/Riyadh"), gated: true)
        let viewModel = harness.viewModel

        let pick = Task { await viewModel.pick(mapPoint) }
        try await harness.resolver.waitUntilAsked()

        viewModel.select(try cairo)
        let chosen = viewModel.location
        harness.resolver.release()
        await pick.value

        #expect(viewModel.location == chosen)
        #expect(!viewModel.isResolving)
    }

    @Test func useCurrentLocationReturnsToAutomatic() throws {
        let harness = makeHarness()
        harness.viewModel.select(try cairo)

        harness.viewModel.useCurrentLocation()

        #expect(harness.settings.draft.location == .automatic)
        #expect(!harness.settings.hasChanges)
        #expect(harness.store.writes.isEmpty)
    }

    @Test func authorizedOfflineListCanReturnToAutomatic() throws {
        let harness = makeHarness(authorization: .authorized, isOnline: false)
        harness.viewModel.select(try cairo)
        #expect(harness.viewModel.mode == .list)

        harness.viewModel.useCurrentLocation()

        #expect(harness.settings.draft.location == .automatic)
        #expect(harness.store.writes.isEmpty)
    }

    /// Not drafted: the prompt is system state (§3.2).
    @Test func askingForAccessGoesStraightToTheSystem() async {
        let harness = makeHarness(authorization: .notDetermined, isOnline: true)

        await harness.viewModel.requestAuthorization()

        #expect(harness.location.promptCount == 1)
        #expect(harness.viewModel.mode == .map)
    }

    // MARK: The list

    @Test func anEmptyQueryOffersTheRegionsCitiesAndTypingSearches() {
        let viewModel = makeHarness(isOnline: false).viewModel

        #expect(viewModel.cities == cities.suggestions(for: Locale(identifier: "en_EG")))
        #expect(viewModel.cities.allSatisfy { $0.country == "EG" })

        viewModel.query = "makk"
        #expect(viewModel.cities.map(\.id).contains(OfflineCityIDs.makkah))

        viewModel.query = "   "
        #expect(viewModel.cities == cities.suggestions(for: Locale(identifier: "en_EG")))
    }

    // MARK: Resolver default

    @Test func aResolverThatKnowsNoZonesStillNamesAPick() async {
        let resolver = StubPlaceNameResolver(name: "Somewhere")

        let resolved = await resolver.resolvedPlace(for: mapPoint)

        #expect(resolved == ResolvedPlace(name: "Somewhere", timeZoneID: nil))
        #expect(await StubPlaceNameResolver(name: nil).resolvedPlace(for: mapPoint) == nil)
    }
}

// MARK: - Doubles

/// A location service whose answer the test changes the way the Settings app would: the system's
/// value moves at once, and `authorization` follows only when re-read — as `CoreLocationService`
/// does on return to the foreground. `@Observable` like the real one.
@Observable
@MainActor
private final class ObservableLocationService: LocationService {
    private(set) var authorization: LocationAuthorization
    @ObservationIgnored var systemAuthorization: LocationAuthorization
    @ObservationIgnored private(set) var refreshCount = 0
    @ObservationIgnored private(set) var promptCount = 0

    init(authorization: LocationAuthorization) {
        self.authorization = authorization
        self.systemAuthorization = authorization
    }

    func refreshAuthorization() {
        refreshCount += 1
        if authorization != systemAuthorization {
            authorization = systemAuthorization
        }
    }

    func requestWhenInUseAuthorization() async -> LocationAuthorization {
        promptCount += 1
        systemAuthorization = .authorized
        authorization = .authorized
        return authorization
    }

    func currentCoordinates() async throws -> Coordinates { .makkah }
}

@Observable
@MainActor
private final class ObservableReachability: NetworkReachability {
    var isOnline: Bool

    init(isOnline: Bool) {
        self.isOnline = isOnline
    }
}

/// Set from `withObservationTracking`'s `@Sendable` change handler.
nonisolated private final class ChangeFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}

@MainActor
private final class NoRefresher: PrayerTimesRefreshing {
    func refresh() async {}
}

/// Answers a map pick's lookup, optionally holding the answer until the test releases it.
///
/// Safety invariant for `@unchecked Sendable`: every mutable field is touched only under `lock`.
nonisolated private final class GatedResolver: PlaceNameResolving, @unchecked Sendable {
    private let lock = NSLock()
    private let answer: ResolvedPlace?
    private let gated: Bool
    private var asked = false
    private var waiting: CheckedContinuation<Void, Never>?
    private var released = false

    init(answer: ResolvedPlace?, gated: Bool) {
        self.answer = answer
        self.gated = gated
    }

    func placeName(for coordinates: Coordinates) async -> String? { answer?.name }

    func resolvedPlace(for coordinates: Coordinates) async -> ResolvedPlace? {
        if gated {
            await withCheckedContinuation { continuation in
                let resumeNow = lock.withLock {
                    asked = true
                    if released { return true }
                    waiting = continuation
                    return false
                }
                if resumeNow { continuation.resume() }
            }
        }
        return answer
    }

    func waitUntilAsked() async throws {
        for _ in 0..<1_000 {
            if lock.withLock({ asked }) { return }
            try await Task.sleep(for: .milliseconds(1))
        }
        Issue.record("the resolver was never asked")
    }

    func release() {
        let continuation = lock.withLock {
            released = true
            defer { waiting = nil }
            return waiting
        }
        continuation?.resume()
    }
}
