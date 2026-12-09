//
//  ReminderContentProviding.swift
//  ThawabForGod
//

import Foundation

/// The words a reminder shows, and the payload its custom view is drawn from.
///
/// Title, subtitle and body are the *collapsed banner* — the three fields iOS renders itself, and
/// the whole of what can be put there: a banner's layout is not customisable, so the only lever is
/// which of those three lines carries which fact, plus the attachment thumbnail
/// `ReminderArtworkProviding` supplies. `presentation` is the expanded view's, read back out of
/// `userInfo` by the content extension.
nonisolated struct ReminderContent: Equatable, Sendable {
    /// The bold first line. The prayer's name.
    let title: String

    /// The line beside it. The prayer's clock time — the fact a reader most often wants from a
    /// reminder they are looking at ten minutes late.
    let subtitle: String

    /// The sentence underneath.
    let body: String

    /// What the content extension redraws from.
    let presentation: ReminderPresentation

    var category: ReminderCategory { presentation.category }

    init(title: String, subtitle: String, body: String, presentation: ReminderPresentation) {
        self.title = title
        self.subtitle = subtitle
        self.body = body
        self.presentation = presentation
    }
}

/// The window-ending notice's words: a title and one sentence.
///
/// Its own type rather than a `ReminderContent`, because it is not a reminder: there is no prayer
/// and no time to put in the subtitle, and no card to draw, so it carries no presentation and is
/// filed under no category. The system's own layout is the right one for it.
nonisolated struct ReminderNoticeContent: Equatable, Sendable {
    let title: String
    let body: String
}

/// Resolves a reminder into the text it carries.
///
/// A seam rather than a call to `LocalizationManager` inside the scheduler, for a reason worth
/// stating: notification text is baked in **when the reminder is scheduled**, not when it is
/// delivered. A pending reminder therefore keeps whatever language was in effect at its last
/// refresh, which is why a language change has to trigger a refresh like a method change does.
/// Naming the seam is what makes that dependency visible instead of buried.
///
/// That rule is why `presentation` carries a raw `Date` and a `Prayer` rather than the formatted
/// strings above them: the *banner* has to be baked, but the expanded card does not, and it is
/// drawn from the payload at the moment the reader pulls it down.
///
/// Nothing about the user goes in here — a prayer name, a time and a fixed sentence. A
/// notification is shown on a locked screen to whoever is holding the phone.
@MainActor
protocol ReminderContentProviding {
    func content(for reminder: PrayerReminder) -> ReminderContent

    /// "Prayer reminders paused. Open Noor to keep them coming." Baked at scheduling time, like
    /// every banner, so it is in the language of the refresh that scheduled it.
    func windowEndContent() -> ReminderNoticeContent

    /// Everything the words depend on beyond the reminder itself — the language, the digits and
    /// the clock — as one comparable value. Part of `ReminderFingerprint`: a refill is skipped
    /// only when this has not moved, so anything that changes a banner's text must change it.
    var signature: String { get }
}
