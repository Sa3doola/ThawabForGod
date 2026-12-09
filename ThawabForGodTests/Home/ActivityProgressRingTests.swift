//
//  ActivityProgressRingTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// Recent activity's ring (Addendum A, T18): how full it is, and what VoiceOver reads for it —
/// "10 of 34" / "١٠ من ٣٤" in the user's digits, never a percentage.
@MainActor
struct ActivityProgressRingTests {

    private func manager(_ language: AppLanguage, digits: NumberSystem) -> LocalizationManager {
        let manager = LocalizationManager(
            settingsStore: InMemorySettingsStore(),
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )
        manager.select(numberSystem: digits)
        return manager
    }

    /// One language's `activity_progress`, read from its own `.lproj` — the manager can only
    /// speak the process's language.
    private func format(_ language: AppLanguage) throws -> String {
        let path = try #require(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return String(
            localized: String.LocalizationValue(L10nKey.activityProgress.rawValue),
            bundle: bundle,
            locale: language.locale
        )
    }

    /// The directional isolates around the digits are for layout; the words are what is tested.
    private func stripped(_ string: String) -> String {
        string.filter { !["\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}"].contains($0) }
    }

    // MARK: Fill

    @Test func theFillIsTheCountOverTheTarget() {
        #expect(ActivityProgressRing.fraction(value: 0, total: 34) == 0)
        #expect(ActivityProgressRing.fraction(value: 17, total: 34) == 0.5)
        #expect(ActivityProgressRing.fraction(value: 34, total: 34) == 1)
    }

    /// Clamped, so a corpus rebuild that shortened a chapter draws a full ring, not an overrun.
    @Test func theFillIsClamped() {
        #expect(ActivityProgressRing.fraction(value: 40, total: 34) == 1)
        #expect(ActivityProgressRing.fraction(value: -3, total: 34) == 0)
    }

    @Test func noTargetIsAnEmptyRing() {
        #expect(ActivityProgressRing.fraction(value: 5, total: 0) == 0)
    }

    // MARK: VoiceOver

    @Test func theValueSaysTheCountAndTheTargetInWesternDigits() {
        let value = ActivityProgressRing.accessibilityValue(value: 10, total: 34, l10n: manager(.english, digits: .latin))
        #expect(value.contains("10"))
        #expect(value.contains("34"))
        #expect(!value.contains("%"), "a format placeholder survived, or a percentage was read")
    }

    @Test func theValueSaysTheCountAndTheTargetInArabicIndicDigits() {
        let value = ActivityProgressRing.accessibilityValue(value: 10, total: 34, l10n: manager(.arabic, digits: .arabicIndic))
        #expect(value.contains("١٠"))
        #expect(value.contains("٣٤"))
        let hasWesternDigit = value.unicodeScalars.contains { ("0"..."9").contains($0) }
        #expect(!hasWesternDigit, "a Western digit in \(value)")
        #expect(!value.contains("%"))
    }

    /// English reads "10 of 34", not "10 slash 34".
    @Test func inEnglishTheValueIsTenOfThirtyFour() throws {
        let value = String(format: try format(.english), "10", "34")
        #expect(stripped(value) == "10 of 34")
    }

    @Test func inArabicTheValueIsTenMinThirtyFour() throws {
        let value = String(format: try format(.arabic), "١٠", "٣٤")
        #expect(stripped(value) == "١٠ من ٣٤")
    }
}
