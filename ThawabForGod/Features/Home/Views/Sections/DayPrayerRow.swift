//
//  DayPrayerRow.swift
//  ThawabForGod
//

import SwiftUI

/// The whole day along the bottom of the hero: six markers, the next one picked out, the ones
/// behind us dimmed.
///
/// It is drawn on the day ramp, inside `NextPrayerCard` — so every colour below resolves through
/// `Theme.onDayRamp` rather than through the app's own palette, and there is no second place this
/// row appears.
///
/// **Two layouts, chosen by type size rather than by measurement.** At ordinary sizes the six
/// entries divide the width evenly, which is what makes the row read as a timeline. At an
/// accessibility size six entries cannot share a phone's width without truncating a name or a
/// time — so the strip *wraps* to three columns and two rows rather than staying one line.
/// `ViewThatFits` could pick between them, but only by measuring an ideal width that an evenly
/// divided grid does not really have; the type size is the thing that actually decides, so it
/// is what the code asks about.
///
/// Wrapping rather than scrolling, and that is the whole of the difference from how this started.
/// A horizontal scroller keeps the timeline intact but puts half the day off-screen behind a
/// gesture, and at an accessibility size the reader least able to read the strip is the one asked
/// to go looking for Maghrib. Three by two shows all six at once, and the day still reads in
/// order — along the first row, then the second.
///
/// **A grid rather than an `HStack`, because only one of them actually divides evenly.** This
/// row was an `HStack` of entries each carrying `.frame(maxWidth: .infinity)`, which reads like
/// six equal columns and is not: a stack gives every child its ideal width first and shares out
/// only what is *left over*. "Dhuhr" over "12:25 PM" has a wider ideal than "Asr" over "3:47 PM",
/// so it kept that head start and the columns came out uneven — with the marker's tile a
/// different width depending on which prayer was next. `GridItem(.flexible())` divides the whole
/// width instead, so the columns are equal whatever the times happen to read.
///
/// **Two highlights, not one** (redesign §4.1). The prayer being counted down to is a **filled**
/// tile — the ramp's cream, with `onRailInk` on it — and the prayer whose window is open is only
/// **tinted**. An outline alone was too quiet on Maghrib's amber. After Isha the strip is the next
/// day's six (`NextPrayerState.stripSchedule`), so the filled tile is tomorrow's Fajr rather than
/// nothing at all.
struct DayPrayerRow: View {
    let state: NextPrayerState

    /// Three for the hero's split arrangement, where six columns of a wide card are each too sparse
    /// to read as a timeline. `nil` decides by type size: six, or three at an accessibility size.
    var columns: Int?

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVGrid(columns: gridItems, alignment: .center, spacing: AppSpacing.xs) {
            entries
        }
    }

    /// One equal column per marker, or three of them.
    ///
    /// `minimum: 0` so the division stays equal at every width rather than falling back on
    /// `GridItem`'s default floor — the entries shrink their own text, which is the behaviour
    /// this row wants when space runs short.
    private var gridItems: [GridItem] {
        Array(
            repeating: GridItem(.flexible(minimum: 0), spacing: AppSpacing.xxs),
            count: columnCount
        )
    }

    /// Six across, or three at an accessibility size — which for six markers is two rows of
    /// three. Three rather than two, because two columns is three rows deep and by then the
    /// strip is a list; and rather than four, because six does not divide by it and the second
    /// row would come out ragged.
    private var columnCount: Int {
        let count = max(state.stripTimes.count, 1)
        if let columns { return min(columns, count) }
        return typeSize.isAccessibilitySize ? min(3, count) : count
    }

    @ViewBuilder
    private var entries: some View {
        ForEach(state.stripTimes) { time in
            DayPrayerEntry(
                time: time,
                marker: state.stripMarker(for: time.prayer),
                timeZone: state.timeZone
            )
        }
    }
}

/// One marker: a symbol, a name, and a time, stacked so the two labels never compete for width.
private struct DayPrayerEntry: View {
    let time: PrayerTime
    let marker: NextPrayerState.DayMarker
    /// The place's clock, which the time is read on.
    let timeZone: TimeZone

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: AppSpacing.xs) {
            Image(systemName: time.prayer.symbol)
                .imageScale(.medium)
                .foregroundStyle(primaryInk)

            DayMarkerLine(text: l10n.string(time.prayer.labelKey), weight: weight)
                .foregroundStyle(primaryInk)

            DayMarkerLine(text: l10n.timeString(time.date, in: timeZone), weight: weight)
                .foregroundStyle(secondaryInk)
                .monospacedDigit()
        }
        // Six columns on a 4.7-inch phone leave about fifty points each, and "Sunrise" and
        // "7:35 PM" both want more than that. Shrinking is the right answer where wrapping is
        // not: a hyphenated "Sun-rise" stacked over a two-line time turns a timeline into a
        // paragraph. The floor is high enough to stay legible, and beyond it the strip wraps to
        // three columns instead — see the type-size branch above.
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .multilineTextAlignment(.center)
        .padding(.vertical, AppSpacing.md)
        // Horizontal padding on this row is width taken straight out of the labels, so it is the
        // smallest step there is.
        .padding(.horizontal, AppSpacing.xxs)
        // The frame before the tile, so the tile is the whole column — six cells of one object,
        // not a badge hugging one label.
        .frame(maxWidth: .infinity)
        .appTile(fill)
        // Behind us, and not the thing being counted down to — the day reads in the direction it
        // is lived, with what is done receding.
        .opacity(marker == .passed ? 0.45 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(marker == .next || marker == .current ? .isSelected : [])
    }

    /// Semibold on the filled tile, so the next prayer's name and time carry their own weight.
    private var weight: Font.Weight { marker == .next ? .semibold : .regular }

    /// Filled for the next prayer, tinted for the open window, bare otherwise.
    private var fill: Color {
        switch marker {
        case .next: theme.accent
        case .current: theme.surface
        case .passed, .ahead: .clear
        }
    }

    /// On the filled tile everything is the dark on-rail ink, which holds contrast on cream at
    /// every ramp stop; elsewhere the ramp's own ink.
    private var primaryInk: Color {
        marker == .next ? theme.onRailInk : theme.textPrimary
    }

    private var secondaryInk: Color {
        marker == .next ? theme.onRailInk : theme.textSecondary
    }
}

/// One of a marker's two lines, always the height of an *unshrunk* line.
///
/// The lines shrink to fit their column (see `DayPrayerEntry`), and a shrunk line is a shorter
/// one. How far a line shrinks depends on its words and its weight — the next prayer's is
/// semibold, so it is wider and shrinks further — so at an accessibility size, three to a row,
/// the strip came out two points taller or shorter depending on which prayer was next, and the
/// hero with it (REVIEW-R2 finding 3). Underneath each line sits an invisible copy at full size,
/// squeezed to no width so it can only ever be one line tall: the line is then that tall whatever
/// it shrinks to, and the height belongs to the type size alone.
private struct DayMarkerLine: View {
    let text: String
    let weight: Font.Weight

    var body: some View {
        ZStack {
            Text(text)
                .appFont(.caption, weight: weight)
                .minimumScaleFactor(1)
                .frame(width: 0)
                .hidden()

            Text(text)
                .appFont(.caption, weight: weight)
        }
    }
}
