//
//  LocalizedReminderContent.swift
//  ThawabForGod
//

import Foundation

/// Reminder text in the language the user has chosen.
///
/// Through `LocalizationManager` rather than `String(localized:)`, for the reason the whole app
/// goes through it: the language is a setting rather than the process's launch language, so
/// only the manager knows which bundle to read. The time goes through it too — `timeString(_:)`,
/// the same call every screen in the app makes — so the digits and the hour cycle on a banner are
/// the ones the reader chose.
///
/// Three lines, and no more: the prayer's name, its time, and one fixed sentence. A notification
/// is displayed on a locked screen, so the least that carries the meaning is the right amount.
@MainActor
struct LocalizedReminderContent: ReminderContentProviding {
    private let l10n: LocalizationManager

    init(l10n: LocalizationManager) {
        self.l10n = l10n
    }

    func content(for reminder: PrayerReminder) -> ReminderContent {
        let body = l10n.string(.notificationPrayerBody)

        return ReminderContent(
            title: l10n.string(reminder.prayer.labelKey),
            // A manual place's time is stated on its own clock, the same one Home shows it on.
            subtitle: reminder.timeZone.map { l10n.timeString(reminder.date, in: $0) }
                ?? l10n.timeString(reminder.date),
            body: body,
            presentation: ReminderPresentation(
                subject: .prayer(reminder.prayer),
                date: reminder.date,
                body: body,
                timeZoneIdentifier: reminder.timeZone?.identifier
            )
        )
    }

    /// The language, the digits, and one fixed instant as the subtitle would print it.
    ///
    /// The printed time rather than `clockFormat`'s raw value, because `.system` defers to the
    /// locale, whose hour cycle can be changed in the Settings app without relaunching this
    /// process — and only the formatted string sees that.
    var signature: String {
        let probe = Date(timeIntervalSinceReferenceDate: 13 * 60 * 60 + 5 * 60)
        return [
            l10n.language.rawValue,
            l10n.numberSystem.rawValue,
            l10n.timeString(probe, in: .gmt)
        ].joined(separator: "|")
    }

    func windowEndContent() -> ReminderNoticeContent {
        ReminderNoticeContent(
            title: l10n.string(.reminderWindowEndTitle),
            body: l10n.string(.reminderWindowEndBody)
        )
    }
}
