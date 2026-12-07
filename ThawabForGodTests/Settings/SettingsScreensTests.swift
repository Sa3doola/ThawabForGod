//
//  SettingsViewModelTests.swift
//  ThawabForGodTests
//

import Foundation
import SwiftUI // LayoutDirection; MEMBER_IMPORT_VISIBILITY means it is not re-exported
import Testing
@testable import ThawabForGod

/// What these check, mostly, is that nothing is *stored* on a view model. Each assertion follows
/// a setting from the screen it is changed on, through the manager that owns it, and on into the
/// store — because a copy living on a view model would pass a naive "did the property change"
/// test and still leave the rest of the app on the old value.
///
/// One suite for the remaining screens rather than one suite per screen, because they share
/// scaffolding: the same store, the same managers, wired the way the composition root wires them.
@MainActor
struct SettingsScreensTests {

    private struct Context {
        let screens: SettingsScreenModels
        let store: InMemorySettingsStore
        let theme: ThemeManager
        let localization: LocalizationManager
        let tips: SpyTipsService
    }

    /// Noon on a fixed day. The sample time is placed at 17:05 relative to whatever this is, in
    /// the machine's own zone, so the clock assertions hold wherever the suite runs.
    /// `nonisolated` so the `@Sendable` clock closure below can read it: the suite is
    /// `@MainActor`, and a main-actor-isolated static crossing into that closure is an error
    /// under the Swift 6 language mode.
    private nonisolated static let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)

    /// - Parameter language: injected rather than read from the test host's bundle, because the
    ///   process language is exactly what these tests need to vary and cannot otherwise.
    private func makeContext(language: AppLanguage = .english) -> Context {
        let store = InMemorySettingsStore()
        let theme = ThemeManager(settingsStore: store)
        let localization = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )
        let tips = SpyTipsService()

        // Named first, because `#if` is not allowed inside an argument list and the field below
        // exists on only one platform — the same shape `AppContainer.settingsScreens()` uses.
        let homeCustomization = HomeCustomizationViewModel(
            getLayout: GetHomeLayoutUseCase(
                repository: HomeLayoutRepository(settingsStore: store)
            ),
            updateLayout: UpdateHomeLayoutUseCase(
                repository: HomeLayoutRepository(settingsStore: store)
            ),
            resetLayout: ResetHomeLayoutUseCase(
                repository: HomeLayoutRepository(settingsStore: store)
            )
        )
        let appearance = AppearanceSettingsViewModel(theme: theme, appIcons: nil)
        let languageAndFormat = LanguageFormatSettingsViewModel(
            localization: localization,
            now: { Self.fixedNow }
        )
        let tipsScreen = TipsSettingsViewModel(resetTips: ResetTipsUseCase(tips: tips))
        let quranSettingsStore = QuranReaderSettings(settingsStore: store)
        let quranIndex = QuranTestData.index(QuranTestData.publicDatabase)
        let quranPacks = ContentPackStore(directory: nil)
        let quranSettings = QuranSettingsViewModel(
            settings: quranSettingsStore,
            reader: QuranReaderViewModel(
                repository: QuranTestData.repository(QuranTestData.publicDatabase),
                settings: quranSettingsStore,
                allowsImmersive: false
            ),
            translations: TranslationRepository(store: quranPacks, index: quranIndex),
            tafsir: TafsirRepository(store: quranPacks, index: quranIndex)
        )

        #if os(macOS)
        let screens = SettingsScreenModels(
            homeCustomization: homeCustomization,
            appearance: appearance,
            languageAndFormat: languageAndFormat,
            calendar: HijriCalendarViewModel.testing(store: store),
            tips: tipsScreen,
            about: AboutViewModel(),
            quranSettings: quranSettings,
            // Covered on its own in `MacSettingsViewModelTests`, which runs on both platforms
            // because nothing in that view model imports AppKit.
            macIntegration: MacSettingsViewModel(
                preferences: MenuBarPreferences(settingsStore: store),
                loginItem: FakeLaunchAtLogin(),
                onMenuBarChanged: {}
            )
        )
        #else
        let screens = SettingsScreenModels(
            homeCustomization: homeCustomization,
            appearance: appearance,
            languageAndFormat: languageAndFormat,
            calendar: HijriCalendarViewModel.testing(store: store),
            tips: tipsScreen,
            about: AboutViewModel(),
            quranSettings: quranSettings
        )
        #endif

        return Context(
            screens: screens,
            store: store,
            theme: theme,
            localization: localization,
            tips: tips
        )
    }

    // MARK: Appearance

    @Test func settingTheAccentDrivesTheThemeAndPersists() {
        let context = makeContext()

        context.screens.appearance.accent = .sapphire

        #expect(context.theme.accent == .sapphire)
        #expect(context.theme.theme.accent == AppColor.accent(.sapphire))
        #expect(context.store.string(for: .accentPalette) == AccentPalette.sapphire.rawValue)
    }

    @Test func settingTheAppearanceDrivesTheThemeAndPersists() {
        let context = makeContext()

        context.screens.appearance.appearance = .dark

        #expect(context.theme.appearance == .dark)
        #expect(context.store.string(for: .appearance) == AppearanceOverride.dark.rawValue)
    }

    /// The other direction. The properties are windows onto the managers, so a change made
    /// anywhere else has to show through — otherwise the screen could display a stale value.
    @Test func aChangeMadeElsewhereShowsThrough() {
        let context = makeContext()

        context.theme.select(accent: .rose)
        context.localization.select(numberSystem: .arabicIndic)

        #expect(context.screens.appearance.accent == .rose)
        #expect(context.screens.languageAndFormat.numberSystem == .arabicIndic)
    }

    // MARK: Language and format

    /// The language is the system's, not the app's: the row reports what the process is running
    /// in and sends the user to the Settings app to change it.
    ///
    /// That it is never *persisted* is not asserted here, because it can no longer be expressed
    /// — `SettingsKey` has no `language` case, so a write would not compile. The compiler is a
    /// better guard than a test for that one, and it is the rule the whole change exists to
    /// keep: a stored language would outrank the system's choice forever.
    @Test func theLanguageIsReportedFromTheProcessRatherThanStored() {
        #expect(makeContext(language: .arabic).screens.languageAndFormat.language == .arabic)
        #expect(makeContext(language: .english).screens.languageAndFormat.language == .english)
    }

    @Test func settingTheDigitsDrivesLocalizationAndPersists() {
        let context = makeContext()

        context.screens.languageAndFormat.numberSystem = .arabicIndic

        #expect(context.localization.numberSystem == .arabicIndic)
        #expect(context.store.string(for: .numberSystem) == NumberSystem.arabicIndic.rawValue)
    }

    @Test func settingTheClockFormatDrivesLocalizationAndPersists() {
        let context = makeContext()

        context.screens.languageAndFormat.clockFormat = .twentyFourHour

        #expect(context.localization.clockFormat == .twentyFourHour)
        #expect(context.store.string(for: .clockFormat) == ClockFormat.twentyFourHour.rawValue)
    }

    // MARK: Live samples

    /// The sample is the only preview of a digit choice the user gets before it is applied to
    /// every number in the app, so it has to be formatted the same way those numbers are.
    @Test func theDigitsSampleFollowsTheChoice() {
        let context = makeContext()

        context.screens.languageAndFormat.numberSystem = .latin
        #expect(context.screens.languageAndFormat.digitsSample == "123")

        context.screens.languageAndFormat.numberSystem = .arabicIndic
        #expect(context.screens.languageAndFormat.digitsSample == "١٢٣")
    }

    @Test func theClockSampleFollowsTheChoice() {
        let context = makeContext()
        context.screens.languageAndFormat.numberSystem = .latin

        context.screens.languageAndFormat.clockFormat = .twentyFourHour
        #expect(context.screens.languageAndFormat.clockSample.contains("17"))

        context.screens.languageAndFormat.clockFormat = .twelveHour
        #expect(context.screens.languageAndFormat.clockSample.contains("5"))
        #expect(!context.screens.languageAndFormat.clockSample.contains("17"))
    }

    // MARK: Tips

    @Test func resettingTipsCallsThroughToTheService() {
        let context = makeContext()

        context.screens.tips.resetTipsTapped()

        #expect(context.tips.resetCount == 1)
        // The flag the footer reads. It is what tells the user the tips come back next launch
        // rather than now — see `ResetTipsUseCase`.
        #expect(context.screens.tips.hasResetTips)
    }

    @Test func tipsHaveNotBeenResetToBeginWith() {
        let context = makeContext()

        #expect(context.screens.tips.hasResetTips == false)
        #expect(context.tips.resetCount == 0)
    }

    // MARK: About

    /// Asserted on the shape rather than on a version, which would fail on the next bump.
    @Test func theVersionReadsAsAVersionAndABuild() {
        let context = makeContext()

        #expect(context.screens.about.versionText.contains(" ("))
        #expect(context.screens.about.versionText.hasSuffix(")"))
    }

    /// The attribution list is the plan's in-app requirement, so its shape is worth pinning:
    /// every entry needs a licence line, and every one that has an upstream needs a link.
    @Test func everySourceCarriesAnAttributionAndALicence() {
        let context = makeContext()
        let l10n = context.localization

        #expect(!context.screens.about.sources.isEmpty)

        for source in context.screens.about.sources {
            #expect(l10n.string(source.titleKey) != source.titleKey.rawValue)
            #expect(l10n.string(source.attributionKey) != source.attributionKey.rawValue)
            #expect(l10n.string(source.licenceKey) != source.licenceKey.rawValue)
        }
    }

    /// Every data set the corpus README says is short of a check carries a warning on screen, and
    /// no others do. If one is ever verified, its note is removed and this test is the reminder to
    /// update the list rather than the screen.
    ///
    /// They are not all short of the *same* check. The adhkar and the divine names are the two the
    /// README says must not ship as verified in V1 at all; the hadith are in the tafsir's position
    /// instead — a fixed classical text that independent transcriptions agree on, which nobody on
    /// this project has read against a printed edition. Both are worth saying, and both are said in
    /// the source's own note rather than sorted into tiers here.
    @Test func theUnverifiedContentIsMarkedAsSuch() {
        let context = makeContext()
        let noted = context.screens.about.sources.filter { $0.noteKey != nil }.map(\.id)

        // The two fonts whose redistribution terms were never confirmed carried the caveat too,
        // until M3 of the Quran migration removed them with the legacy reader. The city list's
        // Arabic names wait on a native reader (`Tools/CityBuilder/README.md`); its note also
        // carries CC BY 4.0's statement of changes.
        #expect(noted.sorted() == ["adhkar", "cities", "hadith", "names"])
    }

}

/// The root list itself, and the two things kept off it.
struct SettingsRouteTests {

    /// `sources` is one level further in — a fact *about* the app rather than a subject of its
    /// own — so it is never a root row on either platform.
    @Test func theRootDoesNotListTheSourcesScreen() {
        #expect(SettingsRoute.root.contains(.sources) == false)
    }

    /// The root is everything this *build* has, less `sources` and `quranPacks` (one level down,
    /// reached from About and from the Quran screen). Both halves matter: a route
    /// filtered out for the wrong platform would be a row opening an empty screen, and one
    /// filtered out that should not be would be a screen with no way to reach it.
    @Test func theRootListsEveryRouteThisBuildHas() {
        let expected = SettingsRoute.allCases.filter { $0.isAvailable && $0 != .sources && $0 != .quranPacks }

        #expect(SettingsRoute.root == expected)
    }

    /// The Mac's own screen — menu bar, Dock icon, login item — exists in both builds and is
    /// offered in only one. Declaring the case everywhere is what keeps `#if` out of the enum
    /// and out of `SettingsView`'s switch.
    @Test func theMacScreenIsOfferedOnlyOnTheMac() {
        #if os(macOS)
        #expect(SettingsRoute.root.contains(.macIntegration))
        #else
        #expect(SettingsRoute.root.contains(.macIntegration) == false)
        #endif
    }

    @Test func homeCustomizationComesFirst() {
        #expect(SettingsRoute.root.first == .homeCustomization)
    }

    @Test func onePrayerTimesEntryReplacesTheImmediateWriteScreens() {
        #expect(SettingsRoute.root.filter { $0 == .prayerTimes }.count == 1)
        #expect(SettingsRoute.prayerTimes.titleKey == .prayerSettingsTitle)
    }

    /// A row with no title is a row nobody can read, and a symbol name is a string the compiler
    /// cannot check — so this is the tripwire for both.
    @Test func everyRouteHasATitleAndASymbol() {
        for route in SettingsRoute.allCases {
            #expect(route.symbol.isEmpty == false)
            #expect(route.titleKey.rawValue.isEmpty == false)
        }
    }
}
