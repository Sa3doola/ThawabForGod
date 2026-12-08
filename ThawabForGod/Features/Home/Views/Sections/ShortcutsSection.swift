//
//  ShortcutsSection.swift
//  ThawabForGod
//

import SwiftUI

/// How many columns the shortcut circles get, or whether they are a list instead.
///
/// **A pure rule rather than an adaptive grid** (redesign P8). `GridItem(.adaptive(minimum:))`
/// fitted as many circles as the width allowed and put the rest on a new row, so five shortcuts
/// on a phone were four and one — an orphan under a full row, reading as a mistake. Here the
/// count comes first: as many columns as there are shortcuts while that fits, and past that the
/// fewest rows that hold them, *balanced*, so six on a phone are three and three rather than five
/// and one.
///
/// **The cap by width class.** Five on a phone, where a sixth circle would leave each one about
/// sixty points for a two-line label. Six at medium, where the section is full width and there is
/// room. Five again at wide, because there the section is a half-width card (§3.2), which is a
/// phone's width again.
///
/// **A list at accessibility sizes**, at every width. At AX5 a circle and two lines of label no
/// longer fit five across anything, and shrinking the words is the one thing an accessibility
/// size asks us not to do — so each shortcut becomes a row whose label wraps freely.
nonisolated enum ShortcutGrid {

    enum Arrangement: Equatable, Sendable {
        case grid(columns: Int)
        case list
    }

    /// The most circles a row may hold in this width class.
    static func maximumColumns(_ widthClass: HomeWidthClass) -> Int {
        switch widthClass {
        case .compact, .wide: 5
        case .medium: 6
        }
    }

    static func arrangement(
        count: Int,
        widthClass: HomeWidthClass,
        isAccessibilitySize: Bool
    ) -> Arrangement {
        guard !isAccessibilitySize else { return .list }

        let cap = maximumColumns(widthClass)
        guard count > cap else { return .grid(columns: max(count, 1)) }

        // The fewest rows that hold them, then the fewest columns that fill those rows. Balancing
        // the columns to the rows is what keeps the last row from being a single circle.
        let rows = (count + cap - 1) / cap
        return .grid(columns: (count + rows - 1) / rows)
    }

    /// How many circles land in each row, top to bottom. What the grid draws, stated as numbers so
    /// the no-orphan rule can be tested without a view.
    static func rowSizes(count: Int, columns: Int) -> [Int] {
        guard count > 0, columns > 0 else { return [] }
        return stride(from: 0, to: count, by: columns).map { min(columns, count - $0) }
    }
}

/// The one-tap circles: the handful of screens this user reaches for, in the order they chose.
///
/// A grid rather than a scrolling row, because a shortcut that has to be scrolled to is not a
/// shortcut. The cap on how many can be shown lives in `HomeLayout` for the same reason, and the
/// columns are `ShortcutGrid`'s.
///
/// **No "Customize" link in the header** (P14). It edits the whole of Home, not this section, and
/// hiding the section took the only way into the editor with it. The toolbar is its home; a
/// circle's context menu offers it as well, because the moment a reader wants to change these is
/// the moment they are holding one.
///
/// At wide widths the section is a half-width card beside the others (§3.5); below that it sits
/// on the page under its heading.
struct ShortcutsSection: View {
    let shortcuts: [HomeShortcut]
    let open: (AppRoute) -> Void

    /// Opens the customization screen, from a circle's context menu.
    let edit: () -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.homeWidthClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HomeSectionHeader(l10n.string(.homeSectionShortcuts))

            if widthClass == .wide {
                HomeCard { items }
            } else {
                items
            }
        }
    }

    @ViewBuilder
    private var items: some View {
        switch ShortcutGrid.arrangement(
            count: shortcuts.count,
            widthClass: widthClass,
            isAccessibilitySize: typeSize.isAccessibilitySize
        ) {
        case .grid(let columns):
            LazyVGrid(
                // `.top` per cell, so a label that wraps to two lines grows its cell downwards
                // and never lifts its circle above the circles beside it.
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: AppSpacing.sm, alignment: .top),
                    count: columns
                ),
                spacing: AppSpacing.lg
            ) {
                ForEach(shortcuts, id: \.self) { shortcut in
                    ShortcutButton(shortcut: shortcut, action: { go(to: shortcut) }, edit: edit)
                }
            }

        case .list:
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                ForEach(shortcuts, id: \.self) { shortcut in
                    ShortcutRow(shortcut: shortcut, action: { go(to: shortcut) }, edit: edit)
                }
            }
        }
    }

    private func go(to shortcut: HomeShortcut) {
        guard let route = shortcut.route else { return }
        open(route)
    }
}

/// "Customize Home", offered from a shortcut held down. The same label as the toolbar button, so
/// one intent has one name.
private struct CustomizeMenuItem: View {
    let edit: () -> Void

    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        Button(l10n.string(.homeCustomizeTitle), systemImage: "slider.horizontal.3", action: edit)
    }
}

/// One circle and its label.
private struct ShortcutButton: View {
    let shortcut: HomeShortcut
    let action: () -> Void
    let edit: () -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    @ScaledMetric private var circle: CGFloat = 57

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.sm) {
                Image(systemName: shortcut.symbol)
                    .appFont(.title3, weight: .medium)
                    .foregroundStyle(theme.accent)
                    .frame(width: circle, height: circle)
                    .background(theme.accent.opacity(0.10), in: .circle)
                    // The edge is what keeps the circle a circle on a tinted ground: at ten per
                    // cent the fill is nearly the page, and without a rule the row reads as five
                    // floating glyphs rather than five targets.
                    .overlay { Circle().strokeBorder(theme.separator) }

                Text(l10n.string(shortcut.labelKey))
                    .appFont(.caption, weight: .semibold)
                    .foregroundStyle(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    // Two lines, *reserved*: every label is two lines tall whether it needs them
                    // or not, so "أسماء الله الحسنى" wrapping does not make its cell taller than
                    // "Qibla"'s and the row below stays a row.
                    .lineLimit(2, reservesSpace: true)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu { CustomizeMenuItem(edit: edit) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// One shortcut at an accessibility size: the glyph and a label that wraps as far as it needs.
private struct ShortcutRow: View {
    let shortcut: HomeShortcut
    let action: () -> Void
    let edit: () -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.md) {
                Image(systemName: shortcut.symbol)
                    .appFont(.body, weight: .medium)
                    .foregroundStyle(theme.accent)
                    .accessibilityHidden(true)

                Text(l10n.string(shortcut.labelKey))
                    .appFont(.body, weight: .medium)
                    .foregroundStyle(theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, AppSpacing.xs)
            // A finger's target on iOS and a pointer's on the Mac, whatever the label's length.
            .frame(minHeight: AppBreakpoint.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu { CustomizeMenuItem(edit: edit) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG
private let previewShortcuts: [HomeShortcut] = [.morningEveningAdhkar, .tasbih, .qibla, .namesOfAllah, .islamicCalendar]

/// The section at a width, with the class Home would measure for it.
private struct ShortcutsPreview: View {
    let width: CGFloat
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var typeSize: DynamicTypeSize = .large
    var shortcuts: [HomeShortcut] = previewShortcuts

    var body: some View {
        let widthClass = AppBreakpoint.homeWidthClass(width: width, isAccessibilitySize: typeSize.isAccessibilitySize)

        HomeComponentPreview(widthClass: widthClass, language: language, scheme: scheme, typeSize: typeSize) { _ in
            if widthClass == .wide {
                // Half the page, as the flow layout deals it.
                HStack(alignment: .top, spacing: HomeFlowPlan.cardGap(widthClass)) {
                    ShortcutsSection(shortcuts: shortcuts, open: { _ in }, edit: {})
                    Color.clear
                }
            } else {
                ShortcutsSection(shortcuts: shortcuts, open: { _ in }, edit: {})
            }
        }
    }
}

#Preview("Compact, EN", traits: .fixedLayout(width: 390, height: 260)) {
    ShortcutsPreview(width: 390)
}

#Preview("Compact, AR", traits: .fixedLayout(width: 390, height: 260)) {
    ShortcutsPreview(width: 390, language: .arabic)
}

#Preview("Compact, AR, dark", traits: .fixedLayout(width: 390, height: 260)) {
    ShortcutsPreview(width: 390, language: .arabic, scheme: .dark)
}

#Preview("Compact, six, AR", traits: .fixedLayout(width: 390, height: 320)) {
    ShortcutsPreview(width: 390, language: .arabic, shortcuts: previewShortcuts + [.hadith])
}

#Preview("Medium, EN", traits: .fixedLayout(width: 700, height: 260)) {
    ShortcutsPreview(width: 700)
}

#Preview("Medium, AR", traits: .fixedLayout(width: 700, height: 260)) {
    ShortcutsPreview(width: 700, language: .arabic)
}

#Preview("Wide, EN", traits: .fixedLayout(width: 1100, height: 300)) {
    ShortcutsPreview(width: 1100)
}

#Preview("Wide, AR", traits: .fixedLayout(width: 1100, height: 300)) {
    ShortcutsPreview(width: 1100, language: .arabic)
}

#Preview("Compact, AX5, AR", traits: .fixedLayout(width: 390, height: 900)) {
    ShortcutsPreview(width: 390, language: .arabic, typeSize: .accessibility5)
}

#Preview("Wide, AX5, AR", traits: .fixedLayout(width: 1100, height: 900)) {
    ShortcutsPreview(width: 1100, language: .arabic, typeSize: .accessibility5)
}
#endif
