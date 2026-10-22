//
//  OnboardingCatalogFlowTests.swift
//  ThawabForGodTests
//

import Foundation
import SwiftUI
import Testing
@testable import ThawabForGod

// MARK: - Doubles

/// A settings store that remembers the order keys were written in, so "the version goes last"
/// is something a test can see.
///
/// Safety invariant for `@unchecked Sendable`: only touched from the test's main actor.
nonisolated final class RecordingSettingsStore: SettingsStore, @unchecked Sendable {
    let base: InMemorySettingsStore
    private(set) var writes: [SettingsKey] = []

    init(base: InMemorySettingsStore = InMemorySettingsStore()) {
        self.base = base
    }

    func string(for key: SettingsKey) -> String? { base.string(for: key) }
    func bool(for key: SettingsKey) -> Bool? { base.bool(for: key) }
    func double(for key: SettingsKey) -> Double? { base.double(for: key) }

    func set(_ value: String?, for key: SettingsKey) { writes.append(key); base.set(value, for: key) }
    func set(_ value: Bool?, for key: SettingsKey) { writes.append(key); base.set(value, for: key) }
    func set(_ value: Double?, for key: SettingsKey) { writes.append(key); base.set(value, for: key) }
}

/// Records every choice the use case hands over.
@MainActor
final class SpyPreferenceWriter: OnboardingPreferenceWriting {
    private(set) var calls: [String] = []

    func select(numberSystem: NumberSystem) { calls.append("numberSystem=\(numberSystem.rawValue)") }
    func select(clockFormat: ClockFormat) { calls.append("clockFormat=\(clockFormat.rawValue)") }
    func select(appearance: AppearanceOverride) { calls.append("appearance=\(appearance.rawValue)") }
    func select(accent: AccentPalette) { calls.append("accent=\(accent.rawValue)") }
    func select(appIcon: AppIconChoice) { calls.append("appIcon=\(appIcon.rawValue)") }
    func setReminder(_ isEnabled: Bool, for prayer: Prayer) { calls.append("reminder.\(prayer.rawValue)=\(isEnabled)") }
    func setLaunchAtLogin(_ isEnabled: Bool) { calls.append("loginItem=\(isEnabled)") }
}

/// A two-version catalog: one page of each phase at version 1, one Features page added at 2.
nonisolated struct TestCatalog: OnboardingCatalog {
    var currentVersion = 2

    func allPages(for platform: OnboardingPlatform) -> [OnboardingPage] {
        [
            page("welcome", .welcome, nil),
            page("language", .languageFormat, .settings),
            page("location", .location, .permissions),
            page("notifications", .notifications, .permissions),
            page("loginItem", .loginItem, .permissions, platforms: .mac),
            page("quran", .feature(.quran), .features),
            page("hadith", .feature(.hadith), .features, since: 2),
            page("ipadOnly", .widgets, .features, platforms: .pad),
            page("ready", .ready, nil),
        ]
    }

    private func page(
        _ id: String, _ kind: OnboardingPageKind, _ phase: OnboardingPhase?,
        platforms: OnboardingPlatforms = .all, since: Int = 1
    ) -> OnboardingPage {
        OnboardingPage(
            id: id, kind: kind, phase: phase, platforms: platforms, since: since,
            title: .onboardingWelcomeTitle, subtitle: .onboardingWelcomeBody
        )
    }
}

// MARK: - Catalog

struct OnboardingCatalogTests {

    private let catalog = TestCatalog()

    @Test func aFullRunShowsEveryPageForThePlatform() {
        let ids = catalog.pages(for: .phone, seenVersion: 0).map(\.id)
        #expect(ids == ["welcome", "language", "location", "notifications", "quran", "hadith", "ready"])
    }

    @Test func platformOnlyPagesStayOnTheirPlatform() {
        #expect(catalog.pages(for: .mac, seenVersion: 0).map(\.id).contains("loginItem"))
        #expect(!catalog.pages(for: .pad, seenVersion: 0).map(\.id).contains("loginItem"))
        #expect(catalog.pages(for: .pad, seenVersion: 0).map(\.id).contains("ipadOnly"))
        #expect(!catalog.pages(for: .phone, seenVersion: 0).map(\.id).contains("ipadOnly"))
    }

    @Test func whatsNewShowsOnlyNewerFeaturesPages() {
        #expect(catalog.pages(for: .phone, seenVersion: 1).map(\.id) == ["hadith"])
        #expect(catalog.pages(for: .phone, seenVersion: 2).isEmpty)
    }

    @Test func theRouteDecisionFollowsTheSeenVersion() {
        #expect(catalog.routeDecision(platform: .phone, seenVersion: 0) == .full)
        #expect(catalog.routeDecision(platform: .phone, seenVersion: 1) == .whatsNew(from: 1))
        #expect(catalog.routeDecision(platform: .phone, seenVersion: 2) == .none)
    }

    /// A version bump with nothing new for this platform is not a What's New.
    @Test func aBumpWithNothingNewHereGoesStraightHome() {
        var catalog = TestCatalog()
        catalog.currentVersion = 3
        #expect(catalog.routeDecision(platform: .phone, seenVersion: 2) == .none)
    }

    /// Noor's own catalog: ids are unique (they are resume keys), and only the Mac has the login item.
    @Test func noorsCatalogIsWellFormed() {
        let noor = NoorOnboardingCatalog()
        for platform in OnboardingPlatform.allCases {
            let ids = noor.pages(for: platform, seenVersion: 0).map(\.id)
            #expect(Set(ids).count == ids.count, "\(platform)")
            #expect(ids.first == "welcome" && ids.last == "ready", "\(platform)")
            #expect(ids.contains("loginItem") == (platform == .mac), "\(platform)")
        }
    }
}

// MARK: - Offline cities

struct OfflineCityTests {

    @Test(arguments: [
        ("ar_EG", OfflineCity?.some(.cairo)),
        ("en_SA", OfflineCity?.some(.makkah)),
        ("en_GB", OfflineCity?.none),
        ("ar_AE", OfflineCity?.none),
    ])
    func theRegionPreselectsACity(identifier: String, expected: OfflineCity?) {
        #expect(OfflineCity.preselected(for: Locale(identifier: identifier)) == expected)
    }

    @Test func everyCityIsAPlausiblePointInTheRegion() {
        for city in OfflineCity.allCases {
            // Every one of the five sits between 20°N–32°N and 29°E–47°E.
            #expect((20...32).contains(city.coordinates.latitude), "\(city)")
            #expect((29...47).contains(city.coordinates.longitude), "\(city)")
        }
    }
}

// MARK: - Draft

struct OnboardingDraftTests {

    @Test func aFreshDraftHasTouchedNothing() {
        #expect(OnboardingDraft().touched.isEmpty)
    }

    @Test func eachSetterRecordsItsField() {
        var draft = OnboardingDraft()
        draft.set(accent: .emerald)
        draft.set(reminder: false, for: .fajr)
        #expect(draft.touched == [.accent, .reminders])
        #expect(draft.reminders == [.fajr: false])
    }

    @Test func aCityIsALocationAndTypedCoordinatesForgetIt() {
        var draft = OnboardingDraft()
        draft.set(city: .riyadh)
        #expect(draft.coordinates == OfflineCity.riyadh.coordinates)
        #expect(draft.touched == [.location])

        draft.set(coordinates: Coordinates(latitude: 1, longitude: 2))
        #expect(draft.city == nil)
    }

    /// Picking the method the region already recommends is not a choice that needs recording.
    @Test func theStateRecordsAMethodOnlyWhenItChanges() {
        var state = OnboardingState(config: CalculationConfig(method: .egyptian, madhab: .shafi))
        state.config.method = .egyptian
        #expect(state.draft.touched.isEmpty)
        state.config.method = .karachi
        #expect(state.draft.touched == [.method])
    }
}

// MARK: - Completing

@MainActor
struct OnboardingCompletionTests {

    @Test func nothingTouchedWritesNoChoice() {
        let writer = SpyPreferenceWriter()
        let useCase = CompleteOnboardingUseCase(repository: SpyOnboardingRepository(), preferences: writer)

        useCase(state: OnboardingState())

        #expect(writer.calls.isEmpty)
    }

    @Test func eachTouchedChoiceReachesItsOwner() {
        let writer = SpyPreferenceWriter()
        let useCase = CompleteOnboardingUseCase(repository: SpyOnboardingRepository(), preferences: writer)
        var state = OnboardingState()
        state.draft.set(numberSystem: .arabicIndic)
        state.draft.set(clockFormat: .twentyFourHour)
        state.draft.set(appearance: .dark)
        state.draft.set(accent: .rose)
        state.draft.set(appIcon: .night)
        state.draft.set(reminder: false, for: .isha)
        state.draft.set(launchAtLogin: true)

        useCase(state: state)

        #expect(Set(writer.calls) == [
            "numberSystem=\(NumberSystem.arabicIndic.rawValue)",
            "clockFormat=\(ClockFormat.twentyFourHour.rawValue)",
            "appearance=\(AppearanceOverride.dark.rawValue)",
            "accent=\(AccentPalette.rose.rawValue)",
            "appIcon=\(AppIconChoice.night.rawValue)",
            "reminder.\(Prayer.isha.rawValue)=false",
            "loginItem=true",
        ])
    }

    /// The whole of plan D5, through the real managers: a run that touched nothing leaves every
    /// optional preference unset, so the device keeps deciding.
    @Test func throughTheRealManagersAnUntouchedRunWritesNoPreference() {
        let store = InMemorySettingsStore()
        let writer = makeWriter(store: store)
        let useCase = CompleteOnboardingUseCase(repository: OnboardingRepository(settingsStore: store), preferences: writer)

        useCase(state: OnboardingState())

        for key: SettingsKey in [.numberSystem, .clockFormat, .appearance, .accentPalette] {
            #expect(store.string(for: key) == nil, "\(key)")
        }
        for key: SettingsKey in [.reminderFajr, .reminderDhuhr, .reminderAsr, .reminderMaghrib, .reminderIsha] {
            #expect(store.bool(for: key) == nil, "\(key)")
        }
        #expect(store.double(for: .onboardingSeenVersion) == 1)
    }

    @Test func throughTheRealManagersOneTouchedChoiceWritesOneKey() {
        let store = InMemorySettingsStore()
        let useCase = CompleteOnboardingUseCase(
            repository: OnboardingRepository(settingsStore: store),
            preferences: makeWriter(store: store)
        )
        var state = OnboardingState()
        state.draft.set(accent: .sapphire)
        state.draft.set(reminder: false, for: .fajr)

        useCase(state: state)

        #expect(store.string(for: .accentPalette) == AccentPalette.sapphire.rawValue)
        #expect(store.string(for: .appearance) == nil)
        #expect(store.bool(for: .reminderFajr) == false)
        #expect(store.bool(for: .reminderIsha) == nil)
    }

    @Test func theVersionIsWrittenLast() {
        let store = RecordingSettingsStore()
        let useCase = CompleteOnboardingUseCase(repository: OnboardingRepository(settingsStore: store), version: 3)

        useCase(state: OnboardingState(coordinates: Coordinates(latitude: 30, longitude: 31)))

        #expect(store.writes.last == .onboardingSeenVersion)
        #expect(store.base.double(for: .onboardingSeenVersion) == 3)
        #expect(store.writes.contains(.latitude))
    }

    /// A What's New run asked nothing about the calculation, so it must not overwrite it.
    @Test func whatsNewLeavesTheCalculationAlone() {
        let store = InMemorySettingsStore(strings: [.calculationMethod: PrayerCalculationMethod.karachi.rawValue])
        let useCase = CompleteOnboardingUseCase(repository: OnboardingRepository(settingsStore: store), version: 2)

        useCase(state: OnboardingState(), isWhatsNew: true)

        #expect(store.string(for: .calculationMethod) == PrayerCalculationMethod.karachi.rawValue)
        #expect(store.double(for: .onboardingSeenVersion) == 2)
    }

    private func makeWriter(store: InMemorySettingsStore) -> OnboardingPreferenceWriter {
        OnboardingPreferenceWriter(
            theme: ThemeManager(settingsStore: store),
            localization: LocalizationManager(
                settingsStore: store,
                numberFormatting: LocaleNumberFormattingService(),
                timeFormatting: LocaleTimeFormattingService()
            ),
            reminders: ReminderPreferences(settingsStore: store),
            appIcons: nil,
            loginItem: nil
        )
    }
}

// MARK: - Version, migration and resume

struct OnboardingVersionTests {

    @Test func aFreshInstallHasSeenNothingAndMigratesNothing() {
        let store = RecordingSettingsStore()
        let repository = OnboardingRepository(settingsStore: store)

        repository.migrateLegacyCompletionFlag()

        #expect(repository.seenVersion == 0)
        #expect(store.writes.isEmpty)
    }

    @Test func theLegacyFlagBecomesVersionOne() {
        let store = InMemorySettingsStore(bools: [.onboardingCompleted: true])
        let repository = OnboardingRepository(settingsStore: store)

        // Read correctly even before the migration has run…
        #expect(repository.seenVersion == 1)
        repository.migrateLegacyCompletionFlag()
        // …and stored as a version once it has.
        #expect(store.double(for: .onboardingSeenVersion) == 1)
        #expect(repository.hasCompletedOnboarding)
    }

    @Test func theMigrationRunsOnce() {
        let store = InMemorySettingsStore(bools: [.onboardingCompleted: true], doubles: [.onboardingSeenVersion: 2])
        let repository = OnboardingRepository(settingsStore: store)

        repository.migrateLegacyCompletionFlag()

        #expect(repository.seenVersion == 2)
    }

    @Test func theResumePageIsSavedAndClearedOnCompletion() {
        let store = InMemorySettingsStore()
        let repository = OnboardingRepository(settingsStore: store)

        repository.saveResumePage("language")
        #expect(repository.resumePageID == "language")

        repository.completeOnboarding(with: nil, version: 1)
        #expect(repository.resumePageID == nil)
    }
}

// MARK: - The paged flow

@MainActor
struct OnboardingPagedFlowTests {

    private func makeViewModel(
        repository: SpyOnboardingRepository = SpyOnboardingRepository(),
        location: MockLocationService? = nil,
        locale: Locale = Locale(identifier: "en_GB"),
        seenVersion: Int = 0
    ) -> OnboardingViewModel {
        OnboardingViewModel(
            locationService: location ?? MockLocationService(),
            notificationService: MockNotificationService(),
            completeOnboarding: CompleteOnboardingUseCase(repository: repository),
            tips: SpyOnboardingTipReporter(),
            locale: locale,
            catalog: TestCatalog(),
            platform: .phone,
            seenVersion: seenVersion,
            repository: repository
        )
    }

    @Test func aRunStartsOnItsFirstPage() {
        let viewModel = makeViewModel()
        #expect(viewModel.currentPage?.id == "welcome")
    }

    @Test func aSavedPageIsResumed() {
        let repository = SpyOnboardingRepository()
        repository.saveResumePage("notifications")

        let viewModel = makeViewModel(repository: repository)

        #expect(viewModel.currentPage?.id == "notifications")
    }

    @Test func savingAResumePointStoresThePageOnScreen() {
        let repository = SpyOnboardingRepository()
        let viewModel = makeViewModel(repository: repository)
        viewModel.jump(to: "language")

        viewModel.saveResumePoint()

        #expect(repository.resumePageID == "language")
    }

    @Test func jumpingToAnUnknownPageDoesNothing() {
        let viewModel = makeViewModel()
        viewModel.jump(to: "nowhere")
        #expect(viewModel.currentPage?.id == "welcome")
    }

    @Test func passingAnUnansweredPermissionPageRecordsItAsSkipped() {
        let viewModel = makeViewModel()
        viewModel.jump(to: "location")
        viewModel.jump(to: "notifications")

        #expect(viewModel.state.location == .skipped)
        #expect(viewModel.state.notifications == .notRequested)
    }

    /// Skipped is not denied: a refusal survives finishing, an unanswered prompt becomes skipped.
    @Test func finishingKeepsSkippedApartFromDenied() async {
        let location = MockLocationService(outcomeOfPrompt: .denied)
        let viewModel = makeViewModel(location: location)
        await viewModel.requestLocationPermission()

        viewModel.finishFlow(.skipped(pageIndex: 2))

        #expect(viewModel.state.location == .denied)
        #expect(viewModel.state.notifications == .skipped)
        #expect(viewModel.isFinished)
    }

    @Test func aDenialInARegionWithAnObviousCitySelectsIt() async {
        let location = MockLocationService(outcomeOfPrompt: .denied)
        let viewModel = makeViewModel(location: location, locale: Locale(identifier: "ar_EG"))

        await viewModel.requestLocationPermission()

        #expect(viewModel.state.draft.city == .cairo)
        #expect(viewModel.state.coordinates == OfflineCity.cairo.coordinates)
    }

    @Test func aDenialElsewhereSelectsNothing() async {
        let location = MockLocationService(outcomeOfPrompt: .denied)
        let viewModel = makeViewModel(location: location, locale: Locale(identifier: "en_GB"))

        await viewModel.requestLocationPermission()

        #expect(viewModel.state.draft.city == nil)
        #expect(!viewModel.state.hasLocation)
    }

    @Test func choosingACityAfterOtherHidesTheCoordinateFields() {
        let viewModel = makeViewModel()
        viewModel.chooseManualCoordinates()
        #expect(viewModel.showsManualCoordinates)

        viewModel.select(city: .madinah)

        #expect(!viewModel.showsManualCoordinates)
        #expect(viewModel.state.coordinates == OfflineCity.madinah.coordinates)
    }

    @Test func aWhatsNewRunHasOnlyTheNewPagesAndWritesNoSeed() {
        let repository = SpyOnboardingRepository(seenVersion: 1)
        let viewModel = makeViewModel(repository: repository, seenVersion: 1)
        #expect(viewModel.pages.map(\.id) == ["hadith"])

        viewModel.finishFlow(.completed)

        #expect(repository.savedSeed == nil)
        #expect(repository.savedVersion == 1)
    }
}

// MARK: - Settings phase (O4)

@MainActor
struct OnboardingSettingsPhaseTests {

    private func makeViewModel(
        store: InMemorySettingsStore = InMemorySettingsStore(),
        language: AppLanguage = .english
    ) -> (OnboardingViewModel, OnboardingPreviewEnvironment) {
        let preview = OnboardingPreviewEnvironment(
            seed: store,
            coordinates: .makkah,
            clock: SystemClockService(),
            hijriDates: HijriDateService()
        )
        let viewModel = OnboardingViewModel(
            locationService: MockLocationService(),
            notificationService: MockNotificationService(),
            completeOnboarding: CompleteOnboardingUseCase(
                repository: OnboardingRepository(settingsStore: store),
                preferences: OnboardingPreferenceWriter(
                    theme: ThemeManager(settingsStore: store),
                    localization: LocalizationManager(
                        settingsStore: store,
                        numberFormatting: LocaleNumberFormattingService(),
                        timeFormatting: LocaleTimeFormattingService()
                    ),
                    reminders: ReminderPreferences(settingsStore: store),
                    appIcons: nil,
                    loginItem: nil
                )
            ),
            tips: SpyOnboardingTipReporter(),
            catalog: TestCatalog(),
            preview: preview,
            currentLanguage: language
        )
        return (viewModel, preview)
    }

    @Test func aChoiceIsDraftedAndPreviewedButNotStored() {
        let store = InMemorySettingsStore()
        let (viewModel, preview) = makeViewModel(store: store)

        viewModel.select(numberSystem: .arabicIndic)
        viewModel.select(accent: .emerald)
        viewModel.select(appearance: .dark)

        #expect(viewModel.state.draft.touched == [.numberSystem, .accent, .appearance])
        #expect(preview.localization.numberSystem == .arabicIndic)
        #expect(preview.theme.accent == .emerald)
        #expect(preview.theme.appearance == .dark)
        // Nothing reaches the real store until the run ends.
        #expect(store.string(for: .numberSystem) == nil)
        #expect(store.string(for: .accentPalette) == nil)
    }

    @Test func theControlsStartFromWhatIsInEffect() {
        let store = InMemorySettingsStore(strings: [.accentPalette: AccentPalette.rose.rawValue])
        let (viewModel, _) = makeViewModel(store: store)

        #expect(viewModel.accent == .rose)
        #expect(viewModel.state.draft.touched.isEmpty)
    }

    @Test func choosingNothingWritesNothing() {
        let store = InMemorySettingsStore()
        let (viewModel, _) = makeViewModel(store: store)

        viewModel.finishFlow(.completed)

        for key: SettingsKey in [.numberSystem, .clockFormat, .appearance, .accentPalette] {
            #expect(store.string(for: key) == nil, "\(key)")
        }
    }

    @Test func eachPickLandsInItsOwnersKeyWhenTheRunEnds() {
        let store = InMemorySettingsStore()
        let (viewModel, _) = makeViewModel(store: store)
        viewModel.select(numberSystem: .arabicIndic)
        viewModel.select(clockFormat: .twentyFourHour)
        viewModel.select(appearance: .light)
        viewModel.select(accent: .sapphire)

        viewModel.finishFlow(.completed)

        #expect(store.string(for: .numberSystem) == NumberSystem.arabicIndic.rawValue)
        #expect(store.string(for: .clockFormat) == ClockFormat.twentyFourHour.rawValue)
        #expect(store.string(for: .appearance) == AppearanceOverride.light.rawValue)
        #expect(store.string(for: .accentPalette) == AccentPalette.sapphire.rawValue)
    }

    @Test func tappingYourOwnLanguageDoesNothing() {
        let (viewModel, preview) = makeViewModel(language: .english)

        viewModel.consider(language: .english)

        #expect(viewModel.pendingLanguage == nil)
        #expect(preview.previewDirection == nil)
    }

    @Test func tappingTheOtherLanguagePreviewsItsDirection() {
        let (viewModel, preview) = makeViewModel(language: .english)

        viewModel.consider(language: .arabic)
        #expect(viewModel.pendingLanguage == .arabic)
        #expect(preview.previewDirection == .rightToLeft)

        viewModel.cancelLanguageSwitch()
        #expect(viewModel.pendingLanguage == nil)
        #expect(preview.previewDirection == nil)
    }

    /// The language is the system's (D4): considering one stores nothing.
    @Test func consideringALanguageStoresNothing() {
        let store = InMemorySettingsStore()
        let (viewModel, _) = makeViewModel(store: store)

        viewModel.consider(language: .arabic)
        viewModel.finishFlow(.completed)

        #expect(viewModel.state.draft.touched.isEmpty)
    }
}
