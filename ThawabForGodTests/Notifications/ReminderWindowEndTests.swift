//
//  ReminderWindowEndTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// The window-ending notice's rules on their own: when it fires, what it is called, which
/// identifiers a refresh may remove, and its words.
@MainActor
struct ReminderWindowEndTests {

    private let firstDay = PrayerTimeFixtures.day(2026, 6, 15)

    @Test func theNoticeIsHalfAnHourAfterTheLatestReminder() {
        let early = PrayerReminder(prayer: .fajr, date: PrayerTimeFixtures.instant(firstDay, hour: 5), id: "a")
        let late = PrayerReminder(prayer: .isha, date: PrayerTimeFixtures.instant(firstDay, hour: 19, minute: 30), id: "b")

        // Order-independent: the latest, not the last in the array.
        #expect(PrayerReminderPlanner.windowEnd(after: [late, early])
                == PrayerTimeFixtures.instant(firstDay, hour: 20))
    }

    @Test func anEmptyPlanHasNoNotice() {
        #expect(PrayerReminderPlanner.windowEnd(after: []) == nil)
    }

    /// The notice is in the reminders' namespace, so it is cleared with them, but it is not a
    /// reminder: it names no day and no prayer.
    @Test func theNoticeIsOwnedButIsNotAReminder() {
        #expect(ReminderIdentifier.windowEnd == "prayer-reminder.window-end")
        #expect(ReminderIdentifier.isOwned(ReminderIdentifier.windowEnd))
        #expect(ReminderIdentifier.parse(ReminderIdentifier.windowEnd) == nil)
    }

    @Test func onlyThePrayerReminderNamespaceIsOwned() {
        #expect(ReminderIdentifier.isOwned("prayer-reminder.2026-06-15.fajr"))
        #expect(!ReminderIdentifier.isOwned("prayer-reminder"))
        #expect(!ReminderIdentifier.isOwned("prayer-reminderish.2026-06-15.fajr"))
        #expect(!ReminderIdentifier.isOwned("quran.daily-ayah"))
    }

    @Test(arguments: [AppLanguage.english, .arabic])
    func theNoticeIsWordedInTheReadersLanguage(_ language: AppLanguage) {
        let l10n = LocalizationManager(
            settingsStore: InMemorySettingsStore(),
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )

        let notice = LocalizedReminderContent(l10n: l10n).windowEndContent()

        #expect(notice.title == l10n.string(.reminderWindowEndTitle))
        #expect(notice.body == l10n.string(.reminderWindowEndBody))
        #expect(!notice.title.isEmpty && notice.title != L10nKey.reminderWindowEndTitle.rawValue)
        #expect(!notice.body.isEmpty && notice.body != L10nKey.reminderWindowEndBody.rawValue)
    }
}
