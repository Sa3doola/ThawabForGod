//
//  PrayerSettingsWiringTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// The Prayer Settings sheet as the composition root builds it (REVIEW-T4): the draft's preview
/// and step 3's screen reloads. `PrayerSettingsTests` drives an isolated harness; these go through
/// `AppContainer`, because both findings were in the wiring that harness does not mount.
@MainActor
struct PrayerSettingsWiringTests {

    private let cairo = ManualPlace(
        coordinates: Coordinates(latitude: 30.0626, longitude: 31.2497),
        name: "Cairo",
        cityID: OfflineCityIDs.cairo,
        timeZoneID: "Africa/Cairo"
    )
    private let london = Coordinates(latitude: 51.5074, longitude: -0.1278)

    /// 2026-06-15 10:00 UTC: a day every method can compute in both cities.
    private let now = Date(timeIntervalSince1970: 1_781_517_600)

    private func makeContainer(
        _ store: InMemorySettingsStore,
        notifications: MockNotificationService? = nil
    ) throws -> AppContainer {
        AppContainer(
            settingsStore: store,
            persistence: try PersistenceController(inMemory: true),
            locationService: MockLocationService(),
            clock: TestClock(now),
            notificationService: notifications ?? MockNotificationService(),
            widgets: NoWidgets(),
            registersBackgroundRefresh: false
        )
    }

    /// Done uses the production factory and triggers one refresh. RootView no longer observes
    /// the calculation/reminder mirrors to start a second request after apply propagates them.
    @Test func oneDoneRefreshesOnceThroughTheProductionFactory() async throws {
        let notifications = MockNotificationService()
        let container = try makeContainer(InMemorySettingsStore(), notifications: notifications)
        let settings = container.makePrayerSettingsViewModel()
        let method: PrayerCalculationMethod = settings.draft.calculation.method == .egyptian
            ? .karachi : .egyptian
        settings.select(method: method)
        settings.setReminder(false, for: .isha)

        let refresh = try #require(settings.requestDone())
        await refresh.value

        #expect(notifications.refreshCount == 1)
        #expect(container.calculationSettings().config.method == method)
        #expect(!container.reminderPreferences.isEnabled(.isha))
    }

    /// Stores a manual pick the way Done would.
    private func storeManual(_ place: ManualPlace, in store: InMemorySettingsStore) {
        let repository = SettingsStorePrayerSettingsRepository(store: store)
        let original = repository.load()
        var draft = original
        draft.location = .manual(place)
        repository.save(draft, from: original)
    }

    @Test func sheetLocationPickerEditsTheSameDraftWithoutWritingUntilDone() throws {
        let store = InMemorySettingsStore()
        let container = try makeContainer(store)
        let settings = container.makePrayerSettingsViewModel()
        let picker = container.makeLocationPickerViewModel(settings: settings)
        let city = try #require(container.offlineCities.city(id: OfflineCityIDs.cairo))

        picker.select(city)

        #expect(picker.location == settings.draft.location)
        #expect(settings.hasChanges)
        #expect(SettingsStorePrayerSettingsRepository(store: store).load().location == .automatic)
    }

    // MARK: High — the automatic draft's preview

    @Test func switchingADraftFromManualToAutomaticPreviewsTheBestKnownPosition() throws {
        let store = InMemorySettingsStore()
        storeManual(cairo, in: store)
        store.recordLastKnown(london)
        let container = try makeContainer(store)

        let viewModel = container.makePrayerSettingsViewModel()
        let cairoPreview = try #require(viewModel.previewSchedule)

        viewModel.select(location: .automatic)
        let automaticPreview = try #require(viewModel.previewSchedule)

        // The same calculation at London on the device's zone, built through the same closure.
        let reference = container.makePrayerSettingsViewModel()
        reference.select(location: .manual(ManualPlace(coordinates: london)))

        #expect(automaticPreview == reference.previewSchedule)
        #expect(automaticPreview != cairoPreview)
    }

    @Test func onboardingsAnswerStandsInWhenThereIsNoFix() throws {
        let store = InMemorySettingsStore()
        storeManual(cairo, in: store)
        store.set(london.latitude, for: .latitude)
        store.set(london.longitude, for: .longitude)
        let container = try makeContainer(store)

        let viewModel = container.makePrayerSettingsViewModel()
        viewModel.select(location: .automatic)

        let reference = container.makePrayerSettingsViewModel()
        reference.select(location: .manual(ManualPlace(coordinates: london)))
        #expect(viewModel.previewSchedule != nil)
        #expect(viewModel.previewSchedule == reference.previewSchedule)
    }

    /// Nothing has ever located the device: automatic has no times to preview, and neither the
    /// stored manual city nor Makkah stands in for it.
    @Test func anAutomaticDraftWithNoKnownPositionPreviewsNothing() throws {
        let store = InMemorySettingsStore()
        storeManual(cairo, in: store)
        let container = try makeContainer(store)

        let viewModel = container.makePrayerSettingsViewModel()
        #expect(viewModel.previewSchedule != nil)

        viewModel.select(location: .automatic)
        #expect(viewModel.previewSchedule == nil)
    }

    @Test func aFreshInstallPreviewsNothing() throws {
        let container = try makeContainer(InMemorySettingsStore())

        #expect(container.makePrayerSettingsViewModel().previewSchedule == nil)
    }

    // MARK: Medium 3 — step 3 reloads Today

    @Test func applyingReloadsAnOpenTodayScreen() async throws {
        let store = InMemorySettingsStore()
        store.recordLastKnown(london)
        let container = try makeContainer(store)

        let today = container.todayPrayerTimesViewModel()
        today.load()
        guard case .ready(let before) = today.phase else {
            Issue.record("Today did not load")
            return
        }

        let settings = container.makePrayerSettingsViewModel()
        let method: PrayerCalculationMethod =
            settings.draft.calculation.method == .ummAlQura ? .egyptian : .ummAlQura
        settings.select(method: method)
        await settings.done()

        // Not loaded again by the screen: only step 3 can have moved it.
        guard case .ready(let after) = today.phase else {
            Issue.record("Today lost its schedule")
            return
        }
        #expect(after != before)

        // And what it moved to is what the new settings give.
        today.load()
        #expect(today.phase == .ready(after))
    }
}

private struct NoWidgets: WidgetRefreshing {
    func reloadAll() {}
    func reload(kind: String) {}
}
