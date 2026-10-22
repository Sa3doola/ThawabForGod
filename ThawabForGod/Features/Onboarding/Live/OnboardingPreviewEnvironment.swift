//
//  OnboardingPreviewEnvironment.swift
//  ThawabForGod
//

import SwiftUI

/// The world the Settings phase's live previews are drawn in (plan §3.5): a theme and a
/// localization manager of their own, and a Home view model, all over an in-memory store.
///
/// **Nothing here is persisted.** The managers are real — the same types the app uses, so the
/// mini Home looks exactly like Home — but their store is an `InMemorySettingsStore`, seeded once
/// from the reader's current choices and then changed only by the draft. The draft is what reaches
/// the real managers, and only at the end of the run (`CompleteOnboardingUseCase`).
@Observable
@MainActor
final class OnboardingPreviewEnvironment {
    let theme: ThemeManager
    let localization: LocalizationManager
    let home: HomeViewModel

    /// The direction the mini Home is drawn in while the reader considers the other language:
    /// a preview of the relaunch, before the sheet explains it. `nil` follows the app.
    var previewDirection: LayoutDirection?

    @ObservationIgnored private let store: InMemorySettingsStore

    /// - Parameters:
    ///   - seed: the reader's real store, read once for the four choices the previews show, so a
    ///     What's New run starts from what the reader already chose. Never written.
    ///   - coordinates: where the sample times are for — the device's last known position, or
    ///     Makkah.
    init(
        seed: any SettingsStore,
        coordinates: Coordinates,
        clock: any ClockService,
        hijriDates: any HijriDateServicing
    ) {
        var strings: [SettingsKey: String] = [:]
        for key: SettingsKey in [.accentPalette, .appearance, .numberSystem, .clockFormat] {
            strings[key] = seed.string(for: key)
        }
        let store = InMemorySettingsStore(strings: strings)
        self.store = store
        self.theme = ThemeManager(settingsStore: store)
        self.localization = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService()
        )
        let schedule = GetPrayerScheduleUseCase(repository: PrayerTimeRepository(engine: PrayerTimeEngine()))
        self.home = HomeViewModel(
            useCase: schedule,
            getLayout: GetHomeLayoutUseCase(repository: HomeLayoutRepository(settingsStore: store)),
            coordinates: coordinates,
            hijriDates: hijriDates,
            calculation: CalculationSettings(config: .default, settingsStore: store),
            clock: clock
        )
        home.refresh()
    }

    /// Draws the mini Home in `language`'s direction, or the app's when `nil`.
    func previewLanguage(_ language: AppLanguage?) {
        previewDirection = language.map { $0 == .arabic ? .rightToLeft : .leftToRight }
    }

    /// Mirrors one draft choice into the previews.
    func apply(numberSystem: NumberSystem) { localization.select(numberSystem: numberSystem) }
    func apply(clockFormat: ClockFormat) { localization.select(clockFormat: clockFormat) }
    func apply(appearance: AppearanceOverride) { theme.select(appearance: appearance) }
    func apply(accent: AccentPalette) { theme.select(accent: accent) }
}
