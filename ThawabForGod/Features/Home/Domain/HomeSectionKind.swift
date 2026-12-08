//
//  HomeSectionKind.swift
//  ThawabForGod
//

import Foundation

/// Everything Home can stack below its header, whether or not it is built yet.
///
/// The enum is the app's list of *possible* sections; `HomeLayout` decides which of them a
/// particular user sees and in what order. Cases are declared in the order a fresh install
/// shows them, which is what makes `HomeLayout.default` a plain map over `allCases` — and what
/// gives the forward-compatibility rule a canonical place to append a case nobody has stored
/// yet.
///
/// **Reserved cases ship now and light up later.** `ayahOfDay` and its neighbours exist here
/// before the features behind them do, so that adding one is a change to `isAvailable` rather
/// than a migration of everybody's stored layout. That is the whole reason the enum is longer
/// than the app.
///
/// A case can also be *withdrawn*, and one has been: `todayTimes` drew the day's six markers as a
/// card of their own until they moved back inside the hero. Nothing had to be migrated — rule 3
/// of `HomeLayout` drops a stored raw value that no longer maps to a case, and the layout either
/// side of it survives.
nonisolated enum HomeSectionKind: String, CaseIterable, Codable, Sendable {
    /// The next-prayer card — the countdown and the day's six markers under it. Pinned, see
    /// `isPinned`.
    case nextPrayer
    case shortcuts
    case continueReading
    /// Above `lastActivity` (redesign D3), so that in the default order it sits beside
    /// `continueReading` and the two short cards can pair. A user with a stored arrangement keeps
    /// theirs: only a never-customized layout is derived from this order.
    case islamicCalendar
    case lastActivity
    case ayahOfDay
    case hadithOfDay
    case duaOfDay

    /// The one section the user does not get to move or hide.
    ///
    /// A constant rather than a scattering of `== .nextPrayer` checks, so the pin can be read
    /// off one line and `HomeLayout`'s invariants can talk about "the pinned section" without
    /// naming it.
    static let pinned: HomeSectionKind = .nextPrayer

    var isPinned: Bool { self == Self.pinned }

    /// Whether the feature behind this section exists yet.
    ///
    /// An unavailable kind is filtered out of the Home stack *and* out of the customization
    /// screen, so a user is never offered a switch that turns on nothing. Flipping one of these
    /// to `true` is the one-line change that ships a reserved section.
    var isAvailable: Bool {
        switch self {
        case .nextPrayer, .shortcuts, .continueReading, .islamicCalendar,
             .lastActivity:
            true
        // Phase 3 and beyond: there is no verse-of-the-day corpus and no hadith of the day yet.
        case .ayahOfDay, .hadithOfDay, .duaOfDay:
            false
        }
    }

    /// How much of Home's width this section takes in a given width class.
    ///
    /// The question is asked of the section rather than answered by the layout, because only the
    /// section knows its own shape. `HomeFlowLayout` reads the answer and never second-guesses it.
    ///
    /// - **Compact**: everything is full width. A phone has one column.
    /// - **Medium**: the two short cards — continue reading and the calendar — are `half`, and pair
    ///   when they are *adjacent* in the user's order (`HomeFlowPlan`). The shortcuts row already
    ///   fills the width with circles, and recent activity is sentences; halving either is
    ///   truncation, not density.
    /// - **Wide**: everything below the hero is `half` and dealt into two columns.
    ///
    /// The pinned hero is `full` at every width: a countdown in half a column is a countdown
    /// nobody can read across a room. The reserved sections are passages (a verse, a hadith, a
    /// du'a), and a passage at half width is two words a line, so they span too.
    func span(in widthClass: HomeWidthClass) -> HomeSectionSpan {
        switch (self, widthClass) {
        case (.nextPrayer, _), (.ayahOfDay, _), (.hadithOfDay, _), (.duaOfDay, _):
            .full
        case (_, .compact):
            .full
        case (.continueReading, .medium), (.islamicCalendar, .medium):
            .half
        case (.shortcuts, .medium), (.lastActivity, .medium):
            .full
        case (.shortcuts, .wide), (.continueReading, .wide), (.islamicCalendar, .wide),
             (.lastActivity, .wide):
            .half
        }
    }

    /// The section's name, for the customization screen — and for the heading a section draws
    /// above itself where it has one.
    var labelKey: L10nKey {
        switch self {
        case .nextPrayer: .homeSectionNextPrayer
        case .shortcuts: .homeSectionShortcuts
        case .continueReading: .homeSectionContinueReading
        case .lastActivity: .homeSectionLastActivity
        case .islamicCalendar: .homeSectionIslamicCalendar
        case .ayahOfDay: .homeSectionAyahOfDay
        case .hadithOfDay: .homeSectionHadithOfDay
        case .duaOfDay: .homeSectionDuaOfDay
        }
    }

    /// The SF Symbol beside its row in the customization screen.
    var symbol: String {
        switch self {
        case .nextPrayer: "clock"
        case .shortcuts: "square.grid.2x2"
        case .continueReading: "book"
        case .lastActivity: "clock.arrow.circlepath"
        case .islamicCalendar: "calendar"
        case .ayahOfDay: "text.quote"
        case .hadithOfDay: "text.book.closed"
        case .duaOfDay: "hands.sparkles"
        }
    }

    /// Whether a fresh install shows this section — and, because unknown kinds are appended
    /// with this value, whether an existing user finds it switched on when it lands.
    ///
    /// Reserved kinds are hidden rather than visible so that shipping one does not silently
    /// rearrange a Home screen somebody had already settled on.
    ///
    /// **This is not a migration, and the calendar card is the case that shows it.** Nothing is
    /// stored until a user edits Home, so a never-customized user is *derived* from this and finds
    /// the card on; a user who has customized has the card stored as hidden — written by a build
    /// where it did not exist — and keeps their Home as it was. It is in the customization list
    /// for them to switch on.
    var defaultVisibility: Bool {
        switch self {
        case .nextPrayer, .shortcuts, .continueReading, .islamicCalendar,
             .lastActivity:
            true
        case .ayahOfDay, .hadithOfDay, .duaOfDay:
            false
        }
    }
}

/// How much of Home's width a section takes: all of it, or half — see
/// `HomeSectionKind.span(in:)`. A `half` section pairs or joins a column only where
/// `HomeFlowPlan` says it may; on its own it still draws full width.
nonisolated enum HomeSectionSpan: Sendable, Equatable {
    case full
    case half
}
