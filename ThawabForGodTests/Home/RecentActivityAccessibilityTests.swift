//
//  RecentActivityAccessibilityTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// What VoiceOver reads for a Recent activity card (REVIEW-A finding 2): one element whose label
/// is the kind and the place, and whose value is the count — said once, in the user's digits.
///
/// The view applies exactly these strings to a combined element and hides the ring and the count
/// beside it; `HomeLayoutTests.testRecentActivityCardIsOneElementReadOnce` checks the tree the app
/// actually publishes.
@MainActor
struct RecentActivityAccessibilityTests {

    private func manager(_ digits: NumberSystem = .latin) -> LocalizationManager {
        let manager = LocalizationManager(
            settingsStore: InMemorySettingsStore(),
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .english
        )
        manager.select(numberSystem: digits)
        return manager
    }

    private func item(
        _ kind: ActivityKind,
        subject: String?,
        value: Int,
        total: Int
    ) -> HomeViewModel.RecentActivityItem {
        HomeViewModel.RecentActivityItem(
            activity: RecentActivity(
                kind: kind,
                subject: "irrelevant",
                progressValue: value,
                progressTotal: total,
                occurredAt: Date(timeIntervalSince1970: 0)
            ),
            subject: subject
        )
    }

    /// One language's format, read from its own `.lproj` — the manager can only speak the
    /// process's language.
    private func format(_ key: L10nKey, _ language: AppLanguage) throws -> String {
        let path = try #require(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return String(localized: String.LocalizationValue(key.rawValue), bundle: bundle, locale: language.locale)
    }

    private func stripped(_ string: String) -> String {
        string.filter { !["\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}"].contains($0) }
    }

    private func hasWesternDigit(_ string: String) -> Bool {
        string.unicodeScalars.contains { ("0"..."9").contains($0) }
    }

    // MARK: Label

    @Test func theLabelIsTheKindThenTheSubject() {
        let l10n = manager()
        let adhkar = item(.adhkar, subject: "Morning", value: 8, total: 24)

        let label = RecentActivityAccessibility.label(for: adhkar, l10n: l10n)
        #expect(label == l10n.string(.homeActivityAccessibilityLabel, l10n.string(.adhkarTitle), "Morning"))
    }

    /// The count is the value, so it is not in the label: said once.
    @Test func theCountIsNotInTheLabel() {
        let l10n = manager()
        for kind in [ActivityKind.adhkar, .tasbih] {
            let label = RecentActivityAccessibility.label(for: item(kind, subject: "Morning", value: 8, total: 24), l10n: l10n)
            #expect(!hasWesternDigit(label), "\(kind): a digit in \(label)")
        }
    }

    @Test func aCountedKindWithNoSubjectIsLabelledByItsKindAlone() {
        let l10n = manager()
        let label = RecentActivityAccessibility.label(for: item(.tasbih, subject: nil, value: 3, total: 33), l10n: l10n)
        #expect(label == l10n.string(.tasbihTitle))
    }

    /// The Quran's place line is its verse; the label carries it, as the card shows it.
    @Test func theQuranLabelCarriesTheVerse() {
        let l10n = manager()
        let quran = item(.quran, subject: "Al-Baqarah", value: 142, total: 286)

        let label = RecentActivityAccessibility.label(for: quran, l10n: l10n)
        #expect(label.hasPrefix(l10n.string(.quranTitle)))
        #expect(label.contains("Al-Baqarah"))
        #expect(label.contains("142"))
    }

    // MARK: Value

    @Test func theValueIsTheCountAgainstTheTarget() {
        let l10n = manager()
        let value = RecentActivityAccessibility.value(for: item(.adhkar, subject: "Morning", value: 8, total: 24), l10n: l10n)
        #expect(value == ActivityProgressRing.accessibilityValue(value: 8, total: 24, l10n: l10n))
    }

    @Test func theValueIsInTheUsersDigits() throws {
        let l10n = manager(.arabicIndic)
        let value = try #require(RecentActivityAccessibility.value(for: item(.adhkar, subject: "Morning", value: 8, total: 24), l10n: l10n))
        #expect(value.contains("٨"))
        #expect(value.contains("٢٤"))
        #expect(!hasWesternDigit(value), "a Western digit in \(value)")
    }

    /// No ring is drawn without a target, so there is nothing to read as a value.
    @Test func noTargetIsNoValue() {
        let l10n = manager()
        #expect(RecentActivityAccessibility.value(for: item(.tasbih, subject: nil, value: 5, total: 0), l10n: l10n) == nil)
    }

    // MARK: The joining format, in both languages

    @Test func inEnglishTheLabelJoinsWithAComma() throws {
        #expect(stripped(String(format: try format(.homeActivityAccessibilityLabel, .english), "Adhkar", "Morning")) == "Adhkar, Morning")
    }

    @Test func inArabicTheLabelJoinsWithAnArabicComma() throws {
        let label = stripped(String(format: try format(.homeActivityAccessibilityLabel, .arabic), "الأذكار", "الصباح"))
        #expect(label.unicodeScalars.contains("\u{060C}"), "no Arabic comma in \(label)")
        #expect(!label.contains(","), "a Latin comma in \(label)")
    }
}
