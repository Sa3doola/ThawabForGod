//
//  PrayerSettingsTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

private let cairo = Coordinates(latitude: 30.0444, longitude: 31.2357)
private let london = Coordinates(latitude: 51.5074, longitude: -0.1278)
private let riyadh = Coordinates(latitude: 24.7136, longitude: 46.6753)
private let cairoPick = ManualPlace(coordinates: cairo, name: "Cairo", cityID: "360630", timeZoneID: "Africa/Cairo")

/// A locale with a recommendation that is not MWL, so "unset" and "MWL" cannot be confused.
private let saudi = Locale(identifier: "en_SA")

// MARK: - The repository

/// `save(_:from:)` writes the keys of what changed and nothing else; `reset()` is D1 exactly.
struct PrayerSettingsRepositoryTests {

    @Test func aFreshStoreLoadsAsAFreshInstall() {
        let settings = SettingsStorePrayerSettingsRepository(store: InMemorySettingsStore(), locale: saudi).load()

        #expect(settings.location == .automatic)
        #expect(settings.calculation == CalculationConfig(method: .ummAlQura, madhab: .shafi))
        #expect(settings.reminders == Set(Prayer.remindable))
    }

    @Test func anUnchangedDraftWritesNothing() {
        let store = RecordingSettingsStore()
        let repository = SettingsStorePrayerSettingsRepository(store: store, locale: saudi)
        let original = repository.load()

        repository.save(original, from: original)

        #expect(store.writes.isEmpty)
    }

    /// The method changed and nothing else, so the madhab, which reads as Shafi, stays unset.
    @Test func aChangedMethodWritesOnlyTheMethod() {
        let store = RecordingSettingsStore()
        let repository = SettingsStorePrayerSettingsRepository(store: store, locale: saudi)
        let original = repository.load()
        var draft = original
        draft.calculation.method = .egyptian

        repository.save(draft, from: original)

        #expect(store.writes == [.calculationMethod])
        #expect(store.string(for: .asrMadhab) == nil)
    }

    @Test func oneCorrectionAndOneReminderWriteTheirTwoKeys() {
        let store = RecordingSettingsStore()
        let repository = SettingsStorePrayerSettingsRepository(store: store, locale: saudi)
        let original = repository.load()
        var draft = original
        draft.calculation.adjustments.set(3, for: .fajr)
        draft.reminders.remove(.isha)

        repository.save(draft, from: original)

        #expect(Set(store.writes) == [.adjustFajr, .reminderIsha])
        #expect(store.double(for: .adjustFajr) == 3)
        #expect(store.bool(for: .reminderIsha) == false)
    }

    /// A correction put back to zero removes its key rather than storing 0.
    @Test func aCorrectionBackToZeroRemovesItsKey() {
        let store = RecordingSettingsStore()
        let repository = SettingsStorePrayerSettingsRepository(store: store, locale: saudi)
        store.set(5.0, for: .adjustAsr)
        let original = repository.load()
        var draft = original
        draft.calculation.adjustments.set(0, for: .asr)

        repository.save(draft, from: original)

        #expect(store.double(for: .adjustAsr) == nil)
    }

    /// A new place writes the place's keys, never onboarding's pair.
    @Test func aNewPlaceWritesOnlyTheLocationKeys() {
        let store = RecordingSettingsStore()
        let repository = SettingsStorePrayerSettingsRepository(store: store, locale: saudi)
        let original = repository.load()
        var draft = original
        draft.location = .manual(cairoPick)

        repository.save(draft, from: original)

        let locationKeys: Set<SettingsKey> = [
            .locationMode, .manualLatitude, .manualLongitude, .manualName, .manualCityID, .manualTimeZone
        ]
        #expect(Set(store.writes).isSubset(of: locationKeys))
        #expect(!store.writes.contains(.latitude))
        #expect(!store.writes.contains(.longitude))
    }

    /// D1, word for word: which keys Restore removes.
    @Test func restoreRemovesExactlyTheD1Keys() {
        #expect(Set(SettingsStorePrayerSettingsRepository.restoredKeys) == [
            .calculationMethod, .asrMadhab,
            .adjustFajr, .adjustDhuhr, .adjustAsr, .adjustMaghrib, .adjustIsha,
            .reminderFajr, .reminderDhuhr, .reminderAsr, .reminderMaghrib, .reminderIsha,
            .locationMode, .manualLatitude, .manualLongitude, .manualName, .manualCityID, .manualTimeZone
        ])
    }

    /// Everything set, then Restore: a fresh install's settings, with onboarding's position and the
    /// last-known cache still there.
    @Test func restoreLeavesAFreshInstallAndKeepsOnboardingsPosition() {
        let store = InMemorySettingsStore()
        store.set(riyadh.latitude, for: .latitude)
        store.set(riyadh.longitude, for: .longitude)
        store.recordLastKnown(london)
        store.set(PrayerCalculationMethod.egyptian.rawValue, for: .calculationMethod)
        store.set(AsrMadhab.hanafi.rawValue, for: .asrMadhab)
        store.store(PrayerTimeAdjustments([.fajr: 2, .dhuhr: -1, .asr: 3, .maghrib: 4, .isha: -5]))
        for prayer in Prayer.remindable {
            store.set(false, for: prayer.reminderSettingsKey!)
        }
        store.store(.manual(cairoPick))
        let repository = SettingsStorePrayerSettingsRepository(store: store, locale: saudi)

        repository.reset()

        for key in SettingsStorePrayerSettingsRepository.restoredKeys {
            #expect(store.string(for: key) == nil, "\(key)")
            #expect(store.bool(for: key) == nil, "\(key)")
            #expect(store.double(for: key) == nil, "\(key)")
        }
        #expect(store.storedCoordinates == riyadh)
        #expect(store.lastKnownCoordinates == london)
        #expect(repository.load() == SettingsStorePrayerSettingsRepository(store: InMemorySettingsStore(), locale: saudi).load())
    }
}

// MARK: - The sheet

@MainActor
struct PrayerSettingsViewModelTests {

    /// The parts of an app a sheet touches, over one store, with every step of an apply logged.
    private struct Harness {
        let store: RecordingSettingsStore
        let log: StepLog
        let calculation: CalculationSettings
        let reminders: ReminderPreferences
        let notifications: StepNotificationService
        let viewModel: PrayerSettingsViewModel
    }

    private func makeHarness(store: RecordingSettingsStore = RecordingSettingsStore()) -> Harness {
        let log = StepLog()
        let repository = LoggingPrayerSettingsRepository(
            base: SettingsStorePrayerSettingsRepository(store: store),
            log: log
        )
        let calculation = CalculationSettings(config: store.effectiveCalculationConfig(), settingsStore: store)
        let reminders = ReminderPreferences(settingsStore: store)
        let notifications = StepNotificationService(log: log, store: store)
        let refresher = PrayerTimesRefresher(
            notifications: notifications,
            widgets: LoggingWidgets(log: log),
            scheduleNextRefresh: { log.append("background") }
        )
        let apply = ApplyPrayerSettingsUseCase(
            repository: repository,
            calculation: calculation,
            reminders: reminders,
            // Step 3 runs after step 2, so the mirrors it reads are already the new values.
            reloadScreens: {
                log.append("screens:\(calculation.config.method.rawValue):\(reminders.enabledPrayers.count)")
            },
            refresher: refresher
        )
        return Harness(
            store: store,
            log: log,
            calculation: calculation,
            reminders: reminders,
            notifications: notifications,
            viewModel: PrayerSettingsViewModel(repository: repository, apply: apply)
        )
    }

    @Test func editsChangeTheDraftOnly() {
        let harness = makeHarness()
        let viewModel = harness.viewModel

        viewModel.select(method: .egyptian)
        viewModel.setAdjustment(4, for: .maghrib)
        viewModel.setReminder(false, for: .fajr)
        viewModel.select(location: .manual(cairoPick))

        #expect(viewModel.hasChanges)
        #expect(harness.store.writes.isEmpty)
    }

    @Test func dismissWritesNothing() {
        let harness = makeHarness()
        let viewModel = harness.viewModel
        viewModel.select(madhab: .hanafi)
        viewModel.setReminder(false, for: .asr)

        viewModel.dismiss()

        #expect(!viewModel.hasChanges)
        #expect(viewModel.draft == viewModel.original)
        #expect(harness.store.writes.isEmpty)
        #expect(harness.log.entries.isEmpty)
    }

    /// Done on an unchanged sheet is a dismissal: no key, no reload, no refill.
    @Test func doneWithNoChangesDoesNothing() async {
        let harness = makeHarness()

        await harness.viewModel.done()

        #expect(harness.store.writes.isEmpty)
        #expect(harness.log.entries.isEmpty)
    }

    @Test func requestDoneWithNoChangesStartsNoRefresh() {
        let harness = makeHarness()

        let refresh = harness.viewModel.requestDone()

        #expect(refresh == nil)
        #expect(harness.store.writes.isEmpty)
        #expect(harness.log.entries.isEmpty)
    }

    @Test func requestDoneCommitsBeforeTheSheetCanDismiss() async {
        let harness = makeHarness()
        harness.viewModel.select(method: .karachi)

        let refresh = harness.viewModel.requestDone()

        #expect(harness.log.entries == ["save", "screens:karachi:5"])
        #expect(harness.store.string(for: .calculationMethod) == PrayerCalculationMethod.karachi.rawValue)
        #expect(!harness.viewModel.hasChanges)

        harness.viewModel.dismiss()
        await refresh?.value
        #expect(harness.log.entries == ["save", "screens:karachi:5", "reminders", "widgets", "background"])
    }

    @Test func cancellingRestoreConfirmationLeavesTheDraftAndStoreAlone() {
        let harness = makeHarness()
        harness.viewModel.select(method: .karachi)
        harness.viewModel.requestRestore()
        #expect(harness.viewModel.isConfirmingRestore)

        harness.viewModel.isConfirmingRestore = false

        #expect(harness.viewModel.hasChanges)
        #expect(harness.store.writes.isEmpty)
        #expect(harness.log.entries.isEmpty)
    }

    @Test func confirmedRestoreCommitsBeforeRefresh() async {
        let store = RecordingSettingsStore()
        store.set(PrayerCalculationMethod.egyptian.rawValue, for: .calculationMethod)
        let harness = makeHarness(store: store)
        harness.viewModel.requestRestore()

        let refresh = harness.viewModel.confirmRestore()

        #expect(!harness.viewModel.isConfirmingRestore)
        #expect(harness.log.entries.first == "reset")
        #expect(harness.log.entries.count == 2)
        #expect(harness.viewModel.draft.calculation.method == CalculationConfig.recommended().method)
        #expect(store.string(for: .calculationMethod) == nil)

        await refresh.value
        #expect(Array(harness.log.entries.suffix(3)) == ["reminders", "widgets", "background"])
    }

    /// Steps 1→6, once each, in order: save, (mirrors), screens, reminders, widgets, background.
    @Test func doneAppliesInOrderOnce() async {
        let harness = makeHarness()
        let viewModel = harness.viewModel
        viewModel.select(method: .karachi)
        viewModel.setReminder(false, for: .isha)

        await viewModel.done()

        #expect(harness.log.entries == ["save", "screens:karachi:4", "reminders", "widgets", "background"])
        #expect(Set(harness.store.writes) == [.calculationMethod, .reminderIsha])
        #expect(harness.calculation.config.method == .karachi)
        #expect(!harness.reminders.isEnabled(.isha))
        #expect(!viewModel.hasChanges)
    }

    /// The widgets reload after the reminders, never before.
    @Test func theWidgetsReloadAfterTheReminders() async throws {
        let harness = makeHarness()
        harness.viewModel.setAdjustment(2, for: .dhuhr)

        await harness.viewModel.done()

        let entries = harness.log.entries
        let reminders = try #require(entries.firstIndex(of: "reminders"))
        let widgets = try #require(entries.firstIndex(of: "widgets"))
        #expect(reminders < widgets)
    }

    /// Restore is D1, in the same order, and the sheet then shows a fresh install's settings.
    @Test func restoreResetsThenAppliesInOrder() async {
        let store = RecordingSettingsStore()
        store.set(PrayerCalculationMethod.egyptian.rawValue, for: .calculationMethod)
        store.set(false, for: .reminderFajr)
        store.store(.manual(cairoPick))
        let harness = makeHarness(store: store)
        let recommended = CalculationConfig.recommended().method.rawValue

        await harness.viewModel.restore()

        #expect(harness.log.entries == ["reset", "screens:\(recommended):5", "reminders", "widgets", "background"])
        #expect(harness.viewModel.draft.location == .automatic)
        #expect(harness.viewModel.draft.reminders == Set(Prayer.remindable))
        #expect(harness.calculation.config == .recommended())
        #expect(store.string(for: .calculationMethod) == nil)
    }

    /// The reminder run reads the store, and by the time it runs the store holds the draft.
    @Test func theRefillReadsTheAppliedValues() async {
        let harness = makeHarness()
        harness.viewModel.select(method: .turkey)

        await harness.viewModel.done()

        #expect(harness.notifications.methodsSeen == [.turkey])
    }
}

// MARK: - The refresher

@MainActor
struct PrayerTimesRefresherTests {

    /// An apply, a foreground and a background wake during one run: at most one more run, and
    /// it reads the values written last.
    @Test(.timeLimit(.minutes(1)))
    func concurrentRequestsCoalesceIntoOneMoreRun() async {
        let store = InMemorySettingsStore()
        store.set(PrayerCalculationMethod.egyptian.rawValue, for: .calculationMethod)
        let log = StepLog()
        let notifications = StepNotificationService(log: log, store: store)
        notifications.pauseNextRun = true
        let refresher = PrayerTimesRefresher(
            notifications: notifications,
            widgets: LoggingWidgets(log: log),
            scheduleNextRefresh: {}
        )

        let first = Task { await refresher.refresh() }
        while !notifications.isPaused { await Task.yield() }

        // While the first run is paused: an apply writes, then a foreground and a background
        // wake ask too, and a second write lands before any of them has run.
        store.set(PrayerCalculationMethod.karachi.rawValue, for: .calculationMethod)
        let apply = Task { await refresher.refresh() }
        let foreground = Task { await refresher.refresh() }
        let background = Task { await refresher.refresh() }
        // Let all three reach the refresher while the first run is still held open.
        for _ in 0..<20 { await Task.yield() }
        store.set(PrayerCalculationMethod.turkey.rawValue, for: .calculationMethod)

        notifications.release()
        await first.value
        await apply.value
        await foreground.value
        await background.value

        #expect(notifications.methodsSeen.count == 2)
        #expect(notifications.methodsSeen.last == .turkey)
        #expect(log.entries.filter { $0 == "widgets" }.count == 2)
    }

    /// Sequential requests are separate runs: coalescing is only for overlap.
    @Test func sequentialRequestsEachRun() async {
        let log = StepLog()
        let notifications = StepNotificationService(log: log, store: InMemorySettingsStore())
        let refresher = PrayerTimesRefresher(
            notifications: notifications,
            widgets: LoggingWidgets(log: log),
            scheduleNextRefresh: { log.append("background") }
        )

        await refresher.refresh()
        await refresher.refresh()

        #expect(log.entries == ["reminders", "widgets", "background", "reminders", "widgets", "background"])
    }
}

// MARK: - The widget, after an apply

/// The widget builds its own timeline from the App Group store. After Done and after Restore, a
/// timeline built from that same store shows the new settings.
@MainActor
struct PrayerSettingsWidgetTests {

    private let engine = PrayerTimeEngine(timeZone: .gmt)
    private let now = PrayerTimeFixtures.instant(PrayerTimeFixtures.day(2026, 6, 15), hour: 0, minute: 30)

    private func widgetDhuhr(_ store: any SettingsStore) throws -> Date? {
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

    private func dhuhr(at coordinates: Coordinates, config: CalculationConfig) throws -> Date? {
        try engine.schedule(for: coordinates, date: now, config: config).time(for: .dhuhr)
    }

    @Test func theWidgetDrawsTheAppliedThenTheRestoredSettings() async throws {
        let store = InMemorySettingsStore()
        store.recordLastKnown(london)
        let repository = SettingsStorePrayerSettingsRepository(store: store)
        let apply = ApplyPrayerSettingsUseCase(
            repository: repository,
            calculation: CalculationSettings(config: store.effectiveCalculationConfig(), settingsStore: store),
            reminders: ReminderPreferences(settingsStore: store),
            reloadScreens: {},
            refresher: PrayerTimesRefresher(
                notifications: MockNotificationService(),
                widgets: LoggingWidgets(log: StepLog()),
                scheduleNextRefresh: {}
            )
        )
        let viewModel = PrayerSettingsViewModel(repository: repository, apply: apply)

        viewModel.select(location: .manual(cairoPick))
        viewModel.select(method: .egyptian)
        viewModel.setAdjustment(5, for: .dhuhr)
        await viewModel.done()

        let applied = CalculationConfig(
            method: .egyptian,
            madhab: .shafi,
            adjustments: PrayerTimeAdjustments([.dhuhr: 5])
        )
        #expect(try widgetDhuhr(store) == dhuhr(at: cairo, config: applied))

        await viewModel.restore()

        #expect(try widgetDhuhr(store) == dhuhr(at: london, config: .recommended()))
    }
}

// MARK: - Doubles

/// Every step of an apply, in the order it happened. Lock-guarded because the widget refresher's
/// protocol is `nonisolated`.
nonisolated final class StepLog: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String] = []

    var entries: [String] { lock.withLock { storage } }

    func append(_ entry: String) {
        lock.withLock { storage.append(entry) }
    }
}

/// The real repository, with `save` and `reset` logged as steps 1.
private nonisolated struct LoggingPrayerSettingsRepository: PrayerSettingsRepositoring {
    let base: SettingsStorePrayerSettingsRepository
    let log: StepLog

    func load() -> PrayerSettings { base.load() }

    func save(_ draft: PrayerSettings, from original: PrayerSettings) {
        log.append("save")
        base.save(draft, from: original)
    }

    func reset() {
        log.append("reset")
        base.reset()
    }
}

private nonisolated struct LoggingWidgets: WidgetRefreshing {
    let log: StepLog
    func reloadAll() { log.append("widgets") }
}

/// A notification service that logs each refill, records the method the store held when it ran,
/// and can hold its next run open until the test releases it.
@MainActor
private final class StepNotificationService: NotificationService {
    private let log: StepLog
    private let store: any SettingsStore
    private var gate: CheckedContinuation<Void, Never>?

    var pauseNextRun = false
    private(set) var methodsSeen: [PrayerCalculationMethod] = []

    /// Whether a run is being held open.
    var isPaused: Bool { gate != nil }

    init(log: StepLog, store: any SettingsStore) {
        self.log = log
        self.store = store
    }

    func authorizationStatus() async -> NotificationAuthorization { .authorized }
    func requestAuthorization() async -> NotificationAuthorization { .authorized }
    func cancelAll() async {}

    func refreshSchedule() async -> ReminderRefreshOutcome {
        log.append("reminders")
        // What the real service would plan from: the store as it is when the run starts.
        methodsSeen.append(store.effectiveCalculationConfig().method)

        if pauseNextRun {
            pauseNextRun = false
            await withCheckedContinuation { gate = $0 }
        }

        // The coarsest answer, so the refresher reloads every widget as these tests expect.
        return .rebuilt
    }

    func release() {
        gate?.resume()
        gate = nil
    }
}
