//
//  SettingsStore.swift
//  ThawabForGod
//

import Foundation

/// Every user preference the app persists. One list so no layer invents its own key.
nonisolated enum SettingsKey: String, CaseIterable, Sendable {
    case accentPalette
    case appearance
    // No `language`: it is the system's, chosen in the app's own page in the Settings app. A key
    // here would outrank that choice forever, which is the exact failure the note above
    // describes — and it is why an in-app switcher was removed rather than repaired.
    case numberSystem
    case clockFormat

    // Seeded by onboarding, read from then on by prayer times, Settings and the reminders.
    /// Legacy: the first onboarding's completion flag. Read once and migrated to
    /// `onboardingSeenVersion` 1; never written any more.
    case onboardingCompleted
    /// The onboarding version the reader last finished (a whole number, stored as a double).
    /// Flow state rather than a preference; written last, when a run ends.
    case onboardingSeenVersion
    /// The page id to resume on after the language step sends the reader to the Settings app,
    /// which relaunches the process. A *cache* the user never chose, like `lastKnownLatitude`:
    /// written only on the way out to Settings, and cleared when the run ends.
    case onboardingResumePage
    case calculationMethod
    case asrMadhab
    // Per-prayer corrections in whole minutes, one key per obligatory prayer. A key exists only
    // while its correction is non-zero: returning a prayer to its computed time removes the key
    // rather than storing a zero. See `PrayerTimeAdjustments` and `SettingsStore+PrayerTimes`.
    case adjustFajr
    case adjustDhuhr
    case adjustAsr
    case adjustMaghrib
    case adjustIsha
    case latitude
    case longitude

    // Where prayer times are computed for, when the reader picked it by hand. `locationMode` is
    // `"manual"` while a pick is in force and unset otherwise (unset = automatic). The rest describe
    // the pick and exist only beside it. **Deliberately not `latitude`/`longitude`**, which stay
    // onboarding's answer: see `PrayerLocation` and `SettingsStore+PrayerTimes`.
    case locationMode
    case manualLatitude
    case manualLongitude
    case manualName
    case manualCityID
    case manualTimeZone

    // Where the app last actually was, as opposed to where onboarding was told it would be.
    // A *cache*, not a preference — the only two keys here that the user never chose — which is
    // why they are separate from the pair above rather than overwriting it. See
    // `SettingsStore+PrayerTimes` for the rule, and `CoreLocationService` for the one writer.
    case lastKnownLatitude
    case lastKnownLongitude

    // The Quran widgets' data: a JSON `QuranWidgetSnapshot` the app writes for the extension to
    // read. Like the pair above, a *cache* the user never chose — rebuilt by the app on launch,
    // so losing it costs nothing and it must never be read as a preference.
    case quranWidgetSnapshot

    // How Home is arranged: which sections, in what order, and which shortcut circles. One key
    // holding the whole value as JSON — see `HomeLayoutRepository` for why it is not nine.
    case homeLayout

    // The Quran reader's own look, all read and written by `QuranReaderSettings`. Unset means the
    // default — the reader has to have moved something for any of these to exist. One key per
    // choice rather than Mushaf's single `readerState` blob, so a reset or a new default touches
    // only what the reader never chose (D4).
    //
    // Three keep the names Noor's own reader gave them: the separated mode's text size, its face
    // (a `ReaderFont` raw value) and keeping the screen awake.
    case readerTextSize
    case readerKeepsScreenAwake
    case readerFont
    // The rest arrived with the Mushaf port. Enums are stored as raw values.
    /// `QuranDisplayMode`. Unset: the printed page where the build has it, separated otherwise.
    case quranDisplayMode
    /// `ReaderTheme`. Unset: Paper.
    case quranReaderTheme
    /// Use the dark page while the system is dark. Unset: on.
    case quranFollowsSystemAppearance
    /// Juz, hizb, quarter and sajdah labels in a Mushaf page's margin. Unset: on.
    case quranShowsMarginMarkers
    /// Separated mode: the enabled translations under each ayah. Unset: on.
    case quranShowsTranslationInSeparated
    /// `PhoneLandscapeLayout`. Unset: one page.
    case quranPhoneLandscape
    /// `FlatOpenLayout`. Unset: a spread.
    case quranFlatOpen
    /// `MushafPageTurnStyle`. Unset: the curl.
    case quranPageTurn
    /// The enabled translations, in order: a JSON `[String]` of pack ids. Unset (or unreadable):
    /// every installed one. An empty list is a real choice — all off.
    case quranEnabledTranslations
    /// The enabled tafsirs, in order: a JSON `[String]` of pack ids. Unset: every installed one.
    case quranEnabledTafsirs
    /// The tafsir the panel opens on. Unset: automatic.
    case quranDefaultTafsir
    /// The last searches the reader submitted, newest first: a JSON `[String]` of what they typed.
    /// Unset: none.
    case quranRecentSearches

    /// How large the adhkar are set. **Its own key rather than `readerTextSize`**, deliberately:
    /// the Quran is read in long sittings on a page the reader chose a paper for, and a dhikr is
    /// one short passage said several times over — the size that suits one is not the size that
    /// suits the other, and a single key would have each screen silently overwrite the other's
    /// answer. Unset until the reader moves the control.
    case adhkarTextSize

    // One per obligatory prayer. Unset means on — a reminder the user has never opinionated
    // about should arrive, and writing `true` at first launch would breach the rule above.
    case reminderFajr
    case reminderDhuhr
    case reminderAsr
    case reminderMaghrib
    case reminderIsha

    // The Mac's menu bar. Both unset by default, and asymmetrically so on purpose: the status
    // item is on unless the user turns it off, because it is the whole reason a Mac build of a
    // prayer-times app is worth having — while hiding the Dock icon is a choice nobody should
    // arrive at by accident. macOS only; the iOS build never reads either.
    case menuBarEnabled
    case menuBarOnly
    // How much of the status item to draw — a `MenuBarStatusStyle` raw value. Unset means
    // `automatic`, which lets the width decide; the other cases pin a rung, for somebody whose
    // menu bar is permanently crowded and who would rather choose once than watch the item grow
    // back every time an app quits.
    case menuBarStatusStyle

    // Hijri calendar: how many days to shift every Hijri date by (−2…+2), so the calculated
    // Umm al-Qura date can be matched to the reader's local moon sighting.
    case hijriDayOffset
    // Whether each day in the Hijri calendar also shows its Gregorian number (unset = off), and
    // which weekday the grid starts on — a `WeekStart` raw value, unset meaning the locale's.
    case showGregorianInCalendar
    case calendarWeekStart
    // Hide the quiet dots for recurring fasts on the month grid (unset = shown).
    case hideRecurringDots
}

/// Small key/value store for user preferences.
///
/// `nonisolated` is explicit: the module default is `MainActor`, but persistence and
/// networking read settings off the main actor.
nonisolated protocol SettingsStore: Sendable {
    func string(for key: SettingsKey) -> String?
    func set(_ value: String?, for key: SettingsKey)

    func bool(for key: SettingsKey) -> Bool?
    func set(_ value: Bool?, for key: SettingsKey)

    func double(for key: SettingsKey) -> Double?
    func set(_ value: Double?, for key: SettingsKey)
}
