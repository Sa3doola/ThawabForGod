//
//  HomeTips.swift
//  ThawabForGod
//

import SwiftUI // `Text`; MEMBER_IMPORT_VISIBILITY means TipKit does not re-export it
import TipKit

/// Home's contextual guidance: the tip itself, the signals its rules read, and the seam the
/// view model reports those signals through.
///
/// Feature-owned on purpose. `Core/Tips` configures the datastore and knows nothing about what
/// any screen wants to say; the content and the eligibility rules live next to the screen they
/// belong to.

// MARK: - Signals

/// The events Home donates. A namespace rather than a member of the tip, because an event is
/// an input that several tips may eventually share.
///
/// `nonisolated` because the module default is `MainActor` and rule evaluation is not: the
/// event is read from inside a `Tip`, which TipKit requires to be `Sendable`.
nonisolated enum HomeTipEvents {
    /// Donated once per appearance of the Home screen.
    static let opened = Tips.Event(id: "home_opened")
}

// MARK: - Identities

/// The ids of Home's tips, in one place.
///
/// TipKit remembers a dismissal by id, so an id is a promise: renaming one re-shows its tip to
/// everyone who already dismissed it, and reusing a retired one would hand a new tip somebody
/// else's dismissal. `all` is what Home registers; `retired` is never to be used again.
nonisolated enum HomeTipID {
    static let hijriDate = "home_hijri_date"
    static let customize = "home_customize"

    /// Every tip Home can show.
    static let all: [String] = [hijriDate, customize]

    /// Ids that belonged to tips since removed.
    ///
    /// `home_tomorrows_prayer` explained the old grey strip after Isha — the countdown on
    /// tomorrow's Fajr above six markers that were all today's. Redesign T6 turned the strip over
    /// to the next day with the countdown, so there is nothing left to explain.
    static let retired: [String] = ["home_tomorrows_prayer"]
}

/// Points to Home's arrangement control after the reader has returned to Home twice.
/// The fixed id preserves TipKit's dismissal across app updates.
nonisolated struct HomeCustomizeTip: Tip {
    let titleText: String
    let messageText: String

    var id: String { HomeTipID.customize }
    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }

    var rules: [Rule] {
        #Rule(HomeTipEvents.opened) { $0.donations.count >= 2 }
    }
}

// MARK: - Tips

/// Explains where the Hijri date in the hero's meta row comes from: Umm al-Qura, a calculated
/// calendar, and a local sighting can put the real date a day either side of it.
///
/// Anchored on the date itself, in the hero's meta row, because the date is what the tip is
/// about. It needs only that Home has been opened a few times.
///
/// The copy is injected already resolved rather than looked up here: strings come from
/// `LocalizationManager`, which is `@MainActor` observable state a `Sendable` tip cannot reach.
/// Passing them in also means the tip follows a language change like every other string on the
/// screen. Identity is the fixed `id`, not the instance, so rebuilding the value on each redraw
/// never resurrects a dismissed tip.
nonisolated struct HomeHijriDateTip: Tip {
    let titleText: String
    let messageText: String

    var id: String { HomeTipID.hijriDate }

    var title: Text { Text(titleText) }
    var message: Text? { Text(messageText) }

    var rules: [Rule] {
        // Not on first launch: someone still finding their way around does not need a footnote
        // about the calendar. The threshold is a literal because `#Rule` compiles the closure
        // into a datastore query and rejects a named constant.
        #Rule(HomeTipEvents.opened) { $0.donations.count >= 3 }
    }
}

// MARK: - Reporting

/// How Home feeds TipKit.
///
/// A protocol so the view model never imports TipKit and its tests never touch a real
/// datastore — donating from a test process would both need `Tips.configure` and leak state
/// between runs.
nonisolated protocol HomeTipReporting: Sendable {
    /// Donates one appearance of the Home screen.
    func homeOpened() async
}

nonisolated struct HomeTipReporter: HomeTipReporting {
    func homeOpened() async {
        await HomeTipEvents.opened.donate()
    }
}
