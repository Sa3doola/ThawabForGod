//
//  Theme.swift
//  ThawabForGod
//

import SwiftUI

/// The semantic colour palette a view sees. Nothing in `Features` may reach past these tokens.
nonisolated struct Theme: Equatable, Sendable {
    var primary: Color
    var accent: Color
    var background: Color
    var surface: Color
    var textPrimary: Color
    var textSecondary: Color
    /// Secondary ink for anything drawn on a glass-capable surface (`appGlass`, or a
    /// `HomeCardSurface.glass` card): the eyebrow, the kind line, the count, the chevron.
    ///
    /// **Darker than `textSecondary` in light mode (#655D55), lighter in dark (#B0A8A0)**, because
    /// those surfaces are translucent and washed with the accent. `TextSecondary` is 4.48:1 on the
    /// bare light page and under 4:1 on a tinted tile; and in dark mode Liquid Glass *lifts* its
    /// ground (to about #3E362D on the strongest tile, measured on iOS 27), where the dark
    /// `TextSecondary` falls to 3.8:1. This ink is at least 5:1 on every ground measured and
    /// modelled (`AppGlassTests`). It is used on every rendering of those surfaces, the solid
    /// fallback included: what a view is drawn on is decided below it, and a stronger secondary
    /// ink on an opaque card is only more legible. `textSecondary` is unchanged everywhere else,
    /// so the rest of the app keeps the ink it was designed in.
    var textSecondaryOnGlass: Color
    var separator: Color
    var success: Color
    var warning: Color
    var danger: Color
    /// The device mockups onboarding draws its pages in. Hardware is the same colour in every
    /// accent, so these never follow the accent, and `onDayRamp` leaves them alone.
    var deviceBezel: Color
    var deviceBezelEdge: Color
    var macAluminum: Color

    /// Builds the palette, letting the user's accent choice override the default accent.
    init(accent palette: AccentPalette = .fallback) {
        self.primary = AppColor.primary
        self.accent = AppColor.accent(palette)
        self.background = AppColor.background
        self.surface = AppColor.surface
        self.textPrimary = AppColor.textPrimary
        self.textSecondary = AppColor.textSecondary
        self.textSecondaryOnGlass = AppColor.textSecondaryOnGlass
        self.separator = AppColor.separator
        self.success = AppColor.success
        self.warning = AppColor.warning
        self.danger = AppColor.danger
        self.deviceBezel = AppColor.deviceBezel
        self.deviceBezelEdge = AppColor.deviceBezelEdge
        self.macAluminum = AppColor.macAluminum
    }

    /// The same palette, inverted onto the day ramp.
    ///
    /// The ramp is dark at every hour, so a view drawn on it needs ink that does not follow the
    /// appearance — `TextPrimary` would go black on Fajr's blue-grey the moment the reader chose
    /// light mode. Rather than have each of those views reach past the palette for a fixed
    /// colour, the *palette* is what changes: a card, a widget or a popover head sets this in the
    /// environment once and everything inside it goes on reading the same tokens it always did.
    ///
    /// `success`, `warning` and `danger` deliberately do **not** move. They are fixed across all
    /// four accents precisely so state means one thing everywhere, and the ramp is not an
    /// exception to that — it is a background, not a different app.
    ///
    /// `background` is clear because there is no ground to draw here: the ramp itself is it.
    var onDayRamp: Theme {
        var palette = self
        palette.background = .clear
        palette.surface = DayRamp.Ink.primary.color.opacity(0.14)
        palette.primary = DayRamp.Ink.primary.color
        palette.textPrimary = DayRamp.Ink.primary.color
        palette.textSecondary = DayRamp.Ink.primary.color.opacity(DayRamp.Ink.secondaryOpacity)
        palette.textSecondaryOnGlass = palette.textSecondary
        palette.separator = DayRamp.Ink.primary.color.opacity(DayRamp.Ink.railOpacity)
        // The warm cream the lattice and the rail are drawn in, so the one accented thing on the
        // ramp belongs to the ramp rather than to whichever of the four accents is selected.
        palette.accent = DayRamp.Ink.railFill.color
        return palette
    }

    /// The ink for text and symbols drawn *on* `onDayRamp.accent` — the next prayer's filled
    /// tile. Not a palette slot, because it only exists on that one fill; it is here so the tile
    /// reads it from the theme like everything else rather than reaching into `DayRamp`.
    var onRailInk: Color {
        DayRamp.Ink.onRail.color
    }

    /// The colour a given accent choice would produce.
    ///
    /// For the one screen that has to show all four at once — the swatch picker in Settings —
    /// rather than only the selected one. It lives here so `AppColor` stays the only file that
    /// names an asset colour, and no view has to reach past the palette to draw a preference.
    func color(of palette: AccentPalette) -> Color {
        AppColor.accent(palette)
    }

    static let fallback = Theme()
}
