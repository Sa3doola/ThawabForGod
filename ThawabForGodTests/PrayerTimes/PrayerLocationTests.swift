//
//  PrayerLocationTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

private let cairo = Coordinates(latitude: 30.0444, longitude: 31.2357)
private let london = Coordinates(latitude: 51.5074, longitude: -0.1278)
private let riyadh = Coordinates(latitude: 24.7136, longitude: 46.6753)

private let cairoPick = ManualPlace(
    coordinates: cairo,
    name: "Cairo",
    cityID: "eg-cairo",
    timeZoneID: "Africa/Cairo"
)

// MARK: - Storing the choice

/// What the six location keys hold, and that a manual pick never touches onboarding's pair.
struct PrayerLocationStorageTests {

    @Test func anEmptyStoreIsAutomatic() {
        #expect(InMemorySettingsStore().prayerLocation == .automatic)
    }

    @Test func aManualPickRoundTrips() {
        let store = InMemorySettingsStore()

        store.store(.manual(cairoPick))

        #expect(store.prayerLocation == .manual(cairoPick))
    }

    /// `latitude`/`longitude` are onboarding's answer and the no-GPS fallback. A pick writes its
    /// own keys only, so Restore (which removes those) cannot leave a manual city behind.
    @Test func aManualPickLeavesOnboardingsCoordinatesAlone() {
        let store = InMemorySettingsStore()
        store.set(riyadh.latitude, for: .latitude)
        store.set(riyadh.longitude, for: .longitude)

        store.store(.manual(cairoPick))

        #expect(store.storedCoordinates == riyadh)
        #expect(store.lastKnownCoordinates == nil)
    }

    /// Automatic is a fresh install's state, so choosing it removes keys rather than writing one.
    @Test func automaticRemovesEveryLocationKey() {
        let store = InMemorySettingsStore()
        store.store(.manual(cairoPick))

        store.store(.automatic)

        #expect(store.prayerLocation == .automatic)
        #expect(store.string(for: .locationMode) == nil)
        #expect(store.double(for: .manualLatitude) == nil)
        #expect(store.double(for: .manualLongitude) == nil)
        #expect(store.string(for: .manualName) == nil)
        #expect(store.string(for: .manualCityID) == nil)
        #expect(store.string(for: .manualTimeZone) == nil)
    }

    /// A map pick has no city id, and must not inherit the previous pick's.
    @Test func aPickWithoutAFieldClearsTheOneBefore() {
        let store = InMemorySettingsStore()
        store.store(.manual(cairoPick))

        let mapPick = ManualPlace(coordinates: london, name: "Westminster", timeZoneID: "Europe/London")
        store.store(.manual(mapPick))

        #expect(store.prayerLocation == .manual(mapPick))
        #expect(store.string(for: .manualCityID) == nil)
    }

    /// Half a place is not a place: a manual mode with no coordinates follows the device.
    @Test func aManualModeWithoutCoordinatesIsAutomatic() {
        let store = InMemorySettingsStore()
        store.set("manual", for: .locationMode)
        store.set(cairo.latitude, for: .manualLatitude)

        #expect(store.prayerLocation == .automatic)
    }

    /// Zero is a good latitude, the trap `storedCoordinates` documents.
    @Test func aManualPickOnTheEquatorIsKept() {
        let store = InMemorySettingsStore()
        let nullIsland = ManualPlace(coordinates: Coordinates(latitude: 0, longitude: 0))

        store.store(.manual(nullIsland))

        #expect(store.prayerLocation == .manual(nullIsland))
    }
}

// MARK: - Resolving the place

struct PrayerPlaceTests {

    private let device = TimeZone(identifier: "Europe/London")!

    /// The bug this task fixes: a fix the app took after the pick must not win over it.
    @Test func aManualPickOutranksTheLastFixAndOnboarding() throws {
        let store = InMemorySettingsStore()
        store.set(riyadh.latitude, for: .latitude)
        store.set(riyadh.longitude, for: .longitude)
        store.recordLastKnown(london)

        store.store(.manual(cairoPick))
        let place = try #require(store.prayerPlace(deviceTimeZone: device))

        #expect(place.coordinates == cairo)
        #expect(place.timeZone.identifier == "Africa/Cairo")
        #expect(place.name == "Cairo")
        #expect(place.isManual)
    }

    @Test func aManualPickWithNoKnownZoneUsesTheDevices() throws {
        let store = InMemorySettingsStore()
        store.store(.manual(ManualPlace(coordinates: cairo, timeZoneID: "Not/AZone")))

        let place = try #require(store.prayerPlace(deviceTimeZone: device))

        #expect(place.timeZone == device)
    }

    /// Automatic is what every consumer read before there was a choice.
    @Test func automaticIsTheBestKnownPositionInTheDevicesZone() throws {
        let store = InMemorySettingsStore()
        store.set(riyadh.latitude, for: .latitude)
        store.set(riyadh.longitude, for: .longitude)

        #expect(try #require(store.prayerPlace(deviceTimeZone: device)).coordinates == riyadh)

        store.recordLastKnown(london)
        let place = try #require(store.prayerPlace(deviceTimeZone: device))

        #expect(place.coordinates == london)
        #expect(place.timeZone == device)
        #expect(place.name == nil)
        #expect(!place.isManual)
    }

    @Test func automaticWithNothingResolvedIsNoPlace() {
        #expect(InMemorySettingsStore().prayerPlace(deviceTimeZone: device) == nil)
    }

    /// Going back to automatic follows the device again.
    @Test func returningToAutomaticFollowsTheDeviceAgain() throws {
        let store = InMemorySettingsStore()
        store.recordLastKnown(london)
        store.store(.manual(cairoPick))

        store.store(.automatic)

        #expect(try #require(store.prayerPlace(deviceTimeZone: device)).coordinates == london)
    }
}

// MARK: - The widget

/// The widget reads the App Group store and may not ask CoreLocation, so the store's answer is
/// the whole story: its times must be the manual city's, not the last fix's.
struct WidgetPrayerLocationTests {

    private let engine = PrayerTimeEngine(timeZone: .gmt)
    private let now = PrayerTimeFixtures.instant(PrayerTimeFixtures.day(2026, 6, 15), hour: 0, minute: 30)

    private func dhuhr(drawnFrom store: InMemorySettingsStore) throws -> Date? {
        let timeline = NextPrayerTimeline(
            schedule: GetPrayerScheduleUseCase(repository: PrayerTimeRepository(engine: engine)),
            settingsStore: store,
            timeZone: .gmt
        )

        guard case .schedule(let day) = try #require(timeline.entries(from: now).first).content else {
            Issue.record("Expected a schedule")
            return nil
        }
        return day.times.first { $0.prayer == .dhuhr }?.date
    }

    private func dhuhr(at coordinates: Coordinates) throws -> Date? {
        try engine.schedule(for: coordinates, date: now, config: .recommended()).time(for: .dhuhr)
    }

    @Test func manualDrawsThePickedCityEvenWithAFixOnRecord() throws {
        let store = InMemorySettingsStore()
        store.recordLastKnown(london)
        store.store(.manual(cairoPick))

        #expect(try dhuhr(drawnFrom: store) == dhuhr(at: cairo))
    }

    @Test func automaticDrawsTheLastFix() throws {
        let store = InMemorySettingsStore()
        store.set(riyadh.latitude, for: .latitude)
        store.set(riyadh.longitude, for: .longitude)
        store.recordLastKnown(london)

        #expect(try dhuhr(drawnFrom: store) == dhuhr(at: london))
    }
}

// MARK: - The reminders

@MainActor
struct ReminderPrayerLocationTests {

    @Test func manualIsUsedAndCoreLocationIsNeverAsked() async {
        let store = InMemorySettingsStore()
        store.store(.manual(cairoPick))
        let location = MockLocationService(authorization: .authorized, coordinatesResult: .success(london))

        let inputs = await AppReminderInputs(location: location, settingsStore: store).currentInputs()

        #expect(inputs.coordinates == cairo)
        #expect(location.coordinatesRequestCount == 0)
    }

    /// Review wave 1, finding 1: the fix was asked for while automatic, and the reader picked a
    /// city before it came back. The answer is the city.
    @Test(.timeLimit(.minutes(1)))
    func aCityPickedWhileAFixIsInFlightWins() async {
        let store = InMemorySettingsStore()
        store.recordLastKnown(riyadh)
        let location = PausedLocationService()
        let inputs = AppReminderInputs(location: location, settingsStore: store)

        let task = Task { await inputs.currentInputs() }
        while !location.isWaiting { await Task.yield() }

        store.store(.manual(cairoPick))
        location.resume(with: london)

        #expect(await task.value.coordinates == cairo)
    }

    @Test func automaticPrefersALiveFix() async {
        let store = InMemorySettingsStore()
        store.set(riyadh.latitude, for: .latitude)
        store.set(riyadh.longitude, for: .longitude)
        let location = MockLocationService(authorization: .authorized, coordinatesResult: .success(london))

        let inputs = await AppReminderInputs(location: location, settingsStore: store).currentInputs()

        #expect(inputs.coordinates == london)
        #expect(location.coordinatesRequestCount == 1)
    }

    @Test func automaticWithoutPermissionFallsBackToTheBestKnown() async {
        let store = InMemorySettingsStore()
        store.set(riyadh.latitude, for: .latitude)
        store.set(riyadh.longitude, for: .longitude)
        let location = MockLocationService(authorization: .denied)

        let inputs = await AppReminderInputs(location: location, settingsStore: store).currentInputs()

        #expect(inputs.coordinates == riyadh)
        #expect(location.coordinatesRequestCount == 0)
    }
}

// MARK: - Home

@MainActor
struct HomePrayerLocationTests {

    private let today = PrayerTimeFixtures.day(2026, 6, 15)

    private func makeViewModel(
        seed: Coordinates,
        location: any LocationService,
        prayerLocation: @escaping () -> PrayerLocation,
        repository: RecordingPrayerTimeRepository,
        reachability: (any NetworkReachability)? = nil
    ) -> HomeViewModel {
        HomeViewModel(
            useCase: GetPrayerScheduleUseCase(repository: repository, calendar: PrayerTimeFixtures.calendar),
            getLayout: HomeLayoutFixtures.getLayout(),
            coordinates: seed,
            locationService: location,
            prayerLocation: prayerLocation,
            reachability: reachability,
            hijriDates: StubHijriDateService(),
            calculation: CalculationSettings(config: .default, settingsStore: InMemorySettingsStore()),
            tips: SpyHomeTipReporter(),
            clock: TestClock(PrayerTimeFixtures.instant(today, hour: 13))
        )
    }

    /// Manual: the picked city is computed for, its own name is on the card, and an authorized
    /// GPS is never asked, so no fix can replace the pick.
    @Test(.timeLimit(.minutes(1)))
    func aManualPickIsUsedAndNoFixIsTaken() async {
        let repository = RecordingPrayerTimeRepository(schedules: [today: PrayerTimeFixtures.schedule(on: today)])
        let location = MockLocationService(authorization: .authorized, coordinatesResult: .success(london))
        let viewModel = makeViewModel(
            seed: .makkah,
            location: location,
            prayerLocation: { .manual(cairoPick) },
            repository: repository
        )

        let task = Task { await viewModel.start() }
        while repository.requestedCoordinates.last != cairo || viewModel.placeName == nil {
            await Task.yield()
        }
        task.cancel()
        await task.value

        #expect(location.coordinatesRequestCount == 0)
        #expect(!repository.requestedCoordinates.contains(london))
        #expect(viewModel.coordinates == cairo)
        #expect(viewModel.placeName == "Cairo")
    }

    /// Automatic is unchanged: an authorized fix replaces the seeded point.
    @Test(.timeLimit(.minutes(1)))
    func automaticStillTakesTheLiveFix() async {
        let repository = RecordingPrayerTimeRepository(schedules: [today: PrayerTimeFixtures.schedule(on: today)])
        let location = MockLocationService(authorization: .authorized, coordinatesResult: .success(london))
        let viewModel = makeViewModel(
            seed: .makkah,
            location: location,
            prayerLocation: { .automatic },
            repository: repository
        )

        let task = Task { await viewModel.start() }
        while repository.requestedCoordinates.last != london {
            await Task.yield()
        }
        task.cancel()
        await task.value

        #expect(location.coordinatesRequestCount == 1)
        #expect(viewModel.coordinates == london)
    }

    // MARK: Transitions (review wave 1)

    /// Finding 1: the city is picked while Home's fix is in flight. The fix is dropped and Home
    /// moves onto the city.
    @Test(.timeLimit(.minutes(1)))
    func aCityPickedWhileHomesFixIsInFlightWins() async {
        let store = InMemorySettingsStore()
        let repository = RecordingPrayerTimeRepository(schedules: [today: PrayerTimeFixtures.schedule(on: today)])
        let location = PausedLocationService()
        let viewModel = makeViewModel(
            seed: .makkah,
            location: location,
            prayerLocation: { store.prayerLocation },
            repository: repository
        )

        let task = Task { await viewModel.start() }
        while !location.isWaiting { await Task.yield() }

        store.store(.manual(cairoPick))
        location.resume(with: london)

        while viewModel.coordinates != cairo { await Task.yield() }
        task.cancel()
        await task.value

        #expect(!repository.requestedCoordinates.contains(london))
        #expect(viewModel.coordinates == cairo)
    }

    /// Finding 2: offline, a switch from a named manual city back to automatic must not leave
    /// the city's name over the automatic place's times, whether or not a fix arrives.
    @Test(.timeLimit(.minutes(1)), arguments: [LocationAuthorization.authorized, .denied])
    func goingAutomaticOfflineDropsTheManualCitysName(authorization: LocationAuthorization) async {
        let store = InMemorySettingsStore()
        store.store(.manual(cairoPick))
        let repository = RecordingPrayerTimeRepository(schedules: [today: PrayerTimeFixtures.schedule(on: today)])
        let location = MockLocationService(authorization: authorization, coordinatesResult: .success(london))
        let viewModel = makeViewModel(
            seed: cairo,
            location: location,
            prayerLocation: { store.prayerLocation },
            repository: repository,
            reachability: StubReachability(isOnline: false)
        )

        var task = Task { await viewModel.start() }
        while viewModel.placeName == nil { await Task.yield() }
        task.cancel()
        await task.value
        #expect(viewModel.placeName == "Cairo")

        store.store(.automatic)
        task = Task { await viewModel.start() }
        // Bounded rather than `while placeName != nil`: the bug is the name staying, and a
        // test that waits for it to go would hang instead of failing.
        let fixPending = { authorization == .authorized && location.coordinatesRequestCount == 0 }
        for _ in 0..<2_000 where viewModel.placeName != nil || fixPending() {
            await Task.yield()
        }
        task.cancel()
        await task.value

        #expect(viewModel.placeName == nil)
        if authorization == .authorized {
            #expect(viewModel.coordinates == london)
        }
    }
}

// MARK: - Doubles

/// A location service whose fix does not arrive until the test says so: the window in which the
/// reader changes their mind.
@MainActor
private final class PausedLocationService: LocationService {
    let authorization: LocationAuthorization = .authorized
    private var pending: CheckedContinuation<Coordinates, Error>?

    /// Whether a fix has been asked for and not yet answered.
    var isWaiting: Bool { pending != nil }

    func requestWhenInUseAuthorization() async -> LocationAuthorization { authorization }

    func currentCoordinates() async throws -> Coordinates {
        try await withCheckedThrowingContinuation { pending = $0 }
    }

    func resume(with coordinates: Coordinates) {
        pending?.resume(returning: coordinates)
        pending = nil
    }
}
