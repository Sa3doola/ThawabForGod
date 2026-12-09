//
//  AppMetrics.swift
//  ThawabForGod
//

import Foundation

/// The spacing scale. Eight steps, and a view may use no number that is not one of them.
///
/// A closed set for the same reason the colours are one: a screen built from `12` and `16` reads
/// as the same system as the screen beside it, and a screen built from `13` and `15` does not.
/// The names are the numbers because the numbers are the vocabulary the design speaks — `.md`
/// would be a second name for a thing that already has one, and it hides which of two adjacent
/// steps a view actually took.
nonisolated enum AppSpacing {
    /// Hairline separation — a kicker from the line it labels.
    static let xxs: CGFloat = 2
    /// Inside a label: a symbol from its word.
    static let xs: CGFloat = 4
    /// Between the lines of one idea.
    static let sm: CGFloat = 8
    /// Between the parts of a card.
    static let md: CGFloat = 12
    /// A card's own padding, and the gap between two cards.
    static let lg: CGFloat = 16
    /// A screen's outer margin.
    static let xl: CGFloat = 24
    /// Between two groups of cards.
    static let xxl: CGFloat = 32
    /// The gap that says a section has ended.
    static let xxxl: CGFloat = 48

    /// A list row's own padding — the one step that is not the same on every platform.
    ///
    /// The design puts Mac rows at 32 points where touch rows are 44, and the reason is the
    /// instrument rather than the taste: a fingertip needs a target it can hit without looking,
    /// and a cursor is a single pixel. Holding the Mac to the phone's number is how a settings
    /// window ends up three screens long and a chapter list shows nine of a hundred and fourteen.
    ///
    /// It is still a step of the scale, not a bespoke number — `md` rather than `10` — so a Mac
    /// row lines up with everything around it. See `AppBreakpoint.minimumTapTarget`, which is the
    /// same argument about the target rather than the padding.
    #if os(macOS)
    static let row: CGFloat = md
    #else
    static let row: CGFloat = lg
    #endif

    /// Home's outer margin, by the width Home is given: 16 on a phone, 24 at medium, 32 wide.
    ///
    /// A phone does not get the screen margin `xl` the rest of the app uses. Home's hero carries a
    /// six-column strip, and on a 375-point phone the 16 points a side that `xl` would spend are
    /// the difference between "4:52 AM" fitting and truncating. Phones conventionally use 16.
    static func homePageMargin(_ widthClass: HomeWidthClass) -> CGFloat {
        switch widthClass {
        case .compact: lg
        case .medium: xl
        case .wide: xxl
        }
    }
}

/// The corner radii. Four steps, and the last is a pill rather than a number.
///
/// **The shape rule.** A card is `lg`. A tile inside a card — the strip's next-prayer tile, the
/// moon tile, an icon tile — is `md`, so the inner corner sits concentric with the outer one
/// rather than matching it. Chips and pills are `pill`; shortcut glyphs are circles. **Every one
/// of them is `.continuous`**, said explicitly in `appCard` and `appTile` rather than left to a
/// default, because a circular-arc corner beside a continuous one is the seam the eye finds first.
///
/// Anything round in this app is round by one of these. `pill` is deliberately an absurd number
/// rather than "half the height": a view that has to measure itself to know its own radius is a
/// view that cannot be composed, and `.rect(cornerRadius:)` clamps to half anyway.
nonisolated enum AppRadius {
    /// Chips, verse markers, the small tiles inside a card.
    static let sm: CGFloat = 6
    /// Controls and inner surfaces.
    static let md: CGFloat = 12
    /// Cards — the default for anything the eye reads as a surface.
    static let lg: CGFloat = 18
    /// Buttons, badges, the shortcut circles.
    static let pill: CGFloat = 999
}

/// How much of the accent a glass surface is washed with (Home redesign, Addendum A, D8).
///
/// **The one place the accent is a ground**, and bounded so it stays one hue: three steps and
/// nothing between them, so a surface is never tinted by a number somebody chose for it. A tint
/// carries no meaning — nothing reads it as state and VoiceOver never mentions it — which is why
/// two neighbouring shortcut tiles on the same step after a reorder are fine.
///
/// The values are what `AppGlassTests` settled. The plan proposed 0.06, 0.10 and 0.14; at 0.14 an
/// amber glyph on its own wash falls to 2.9:1 in light mode, under the 3:1 a non-text mark needs,
/// and the ceiling is about 0.11. So `strong` is 0.10 and the steps below it keep the plan's
/// spacing. Raise one and that test is the thing that says whether you may.
///
/// `textSecondary` cannot meet AA on any step — in light mode it is 4.48:1 on the bare page,
/// before any wash, and about 3.9:1 under `strong` — so secondary text on a glass surface uses
/// `Theme.textSecondaryOnGlass`, which the same test holds at 4.5:1 or better under `strong` —
/// modelled, and on the grounds measured from the rendered glass and material previews.
///
/// Only `appGlass` reads `opacity`. A view that wants a tinted surface asks for a step.
nonisolated enum AppGlassTint: CaseIterable, Sendable {
    /// Glass with no wash — the surface that holds other things, such as the AX shortcut list.
    case none
    case faint
    case soft
    case strong

    /// The accent's opacity at this step.
    var opacity: Double {
        switch self {
        case .none: 0
        case .faint: 0.04
        case .soft: 0.07
        case .strong: 0.10
        }
    }
}
