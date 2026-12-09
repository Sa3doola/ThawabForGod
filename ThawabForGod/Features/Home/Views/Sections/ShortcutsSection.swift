//
//  ShortcutsSection.swift
//  ThawabForGod
//

import SwiftUI

/// How many columns the shortcut tiles get, or whether they are a list instead.
///
/// **Columns by the width the grid actually has** (Addendum A, T17, replacing T8's count rule).
/// The tiles carry a glyph and a two-line label on glass, so a tile has a width below which it
/// stops being a tile; the rule fits as many of those as the grid's own measured width holds,
///
///     columns = clamp(⌊(width + gap) / (minimumTile + gap)⌋, 2, cap(class)),
///
/// and never more than there are shortcuts. Two at the least, because one column of wide tiles
/// is the AX list without the reason for it. The caps — three on a phone, four from medium up —
/// stop a tile turning into a banner on a wide column.
///
/// **A one-tile last row spans the row** (D10). With two columns an odd count leaves a single
/// tile under a full row — P8's orphan again — and balancing cannot help when the width allows
/// only two. So that tile takes the whole row rather than leaving a hole beside it.
///
/// **A list at accessibility sizes**, at every width. At AX5 a tile's label no longer fits two
/// lines of anything, and shrinking the words is the one thing an accessibility size asks us not
/// to do — so each shortcut becomes a row whose label wraps freely.
nonisolated enum ShortcutGrid {

    enum Arrangement: Equatable, Sendable {
        case grid(columns: Int)
        case list
    }

    /// One row of the grid, top to bottom.
    enum Row: Equatable, Sendable {
        /// This many tiles, each one column wide.
        case tiles(Int)
        /// One tile, alone on the last row, drawn the row's full width (D10).
        case spanning
    }

    /// The narrowest a tile may be at the default text size, before `@ScaledMetric` scales it.
    static let minimumTileWidth: CGFloat = 140

    /// The gap between two tiles, across and down.
    static let spacing: CGFloat = AppSpacing.md

    /// The most tiles a row may hold in this width class.
    static func maximumColumns(_ widthClass: HomeWidthClass) -> Int {
        switch widthClass {
        case .compact: 3
        case .medium, .wide: 4
        }
    }

    static func arrangement(
        count: Int,
        availableWidth: CGFloat,
        minimumTileWidth: CGFloat = minimumTileWidth,
        spacing: CGFloat = spacing,
        widthClass: HomeWidthClass,
        isAccessibilitySize: Bool
    ) -> Arrangement {
        guard !isAccessibilitySize else { return .list }

        let fitting = Int(((max(availableWidth, 0) + spacing) / (minimumTileWidth + spacing)).rounded(.down))
        let clamped = min(max(fitting, 2), maximumColumns(widthClass))
        return .grid(columns: max(min(clamped, count), 1))
    }

    /// The rows the grid draws, top to bottom. Stated as values so the no-hole rule can be tested
    /// without a view.
    static func rowSizes(count: Int, columns: Int) -> [Row] {
        guard count > 0, columns > 0 else { return [] }
        return stride(from: 0, to: count, by: columns).map { start in
            let tiles = min(columns, count - start)
            return tiles == 1 && columns > 1 ? .spanning : .tiles(tiles)
        }
    }
}

/// The one-tap tiles: the handful of screens this user reaches for, in the order they chose.
///
/// A grid rather than a scrolling row, because a shortcut that has to be scrolled to is not a
/// shortcut. The cap on how many can be shown lives in `HomeLayout` for the same reason, and the
/// columns are `ShortcutGrid`'s, from the width this section measures for itself.
///
/// **No card around the grid, at any width** (§8.1). The tiles are glass, and glass inside glass
/// is a smear rather than a surface; at wide the heading and the tiles sit in the half-width
/// column on the page like everything else.
///
/// **No "Customize" link in the header** (P14). It edits the whole of Home, not this section, and
/// hiding the section took the only way into the editor with it. The toolbar is its home; a
/// tile's context menu offers it as well, because the moment a reader wants to change these is
/// the moment they are holding one.
struct ShortcutsSection: View {
    let shortcuts: [HomeShortcut]
    let open: (AppRoute) -> Void

    /// Opens the customization screen, from a tile's context menu.
    let edit: () -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.homeWidthClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The grid's own width, measured — not the page's, which at wide is twice it.
    @State private var width: CGFloat = 0
    @ScaledMetric private var minimumTileWidth: CGFloat = ShortcutGrid.minimumTileWidth

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HomeSectionHeader(l10n.string(.homeSectionShortcuts))

            items
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
    }

    @ViewBuilder
    private var items: some View {
        switch ShortcutGrid.arrangement(
            count: shortcuts.count,
            availableWidth: width,
            minimumTileWidth: minimumTileWidth,
            widthClass: widthClass,
            isAccessibilitySize: typeSize.isAccessibilitySize
        ) {
        case .grid(let columns):
            // One glass effect for the whole grid rather than one per tile.
            AppGlassGroup(spacing: ShortcutGrid.spacing) {
                ShortcutTileGrid(shortcuts: shortcuts, columns: columns, open: go(to:), edit: edit)
            }

        case .list:
            ShortcutList(shortcuts: shortcuts, open: go(to:), edit: edit)
        }
    }

    private func go(to shortcut: HomeShortcut) {
        guard let route = shortcut.route else { return }
        open(route)
    }
}

/// The tiles in rows of `columns`, each row's tiles sharing its width equally.
///
/// Rows of `HStack`s rather than a `LazyVGrid`, because a grid cannot span one cell across a row
/// (D10) and eight tiles have nothing to be lazy about.
private struct ShortcutTileGrid: View {
    let shortcuts: [HomeShortcut]
    let columns: Int
    let open: (HomeShortcut) -> Void
    let edit: () -> Void

    var body: some View {
        let rows = ShortcutGrid.rowSizes(count: shortcuts.count, columns: columns)

        VStack(spacing: ShortcutGrid.spacing) {
            ForEach(Array(zip(rows.indices, rows)), id: \.0) { index, row in
                let start = index * columns
                let tiles = Array(shortcuts[start ..< start + row.tileCount])

                HStack(alignment: .top, spacing: ShortcutGrid.spacing) {
                    ForEach(tiles, id: \.self) { shortcut in
                        ShortcutTile(shortcut: shortcut, action: { open(shortcut) }, edit: edit)
                    }

                    // A short last row keeps its tiles one column wide; only a lone tile spans.
                    if case .tiles(let count) = row, count < columns {
                        ForEach(count ..< columns, id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
                        }
                    }
                }
                // Every tile in a row as tall as the tallest, so the glass edges line up.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private extension ShortcutGrid.Row {
    var tileCount: Int {
        switch self {
        case .tiles(let count): count
        case .spanning: 1
        }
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

/// One tile: the glyph at the leading top, the label under it, on glass.
private struct ShortcutTile: View {
    let shortcut: HomeShortcut
    let action: () -> Void
    let edit: () -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Image(systemName: shortcut.symbol)
                    .appFont(.title3, weight: .medium)
                    .foregroundStyle(theme.accent)
                    .accessibilityHidden(true)

                Text(l10n.string(shortcut.labelKey))
                    .appFont(.subheadline, weight: .semibold)
                    .foregroundStyle(theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    // Two lines, *reserved*: every label is two lines tall whether it needs them
                    // or not, so "أسماء الله الحسنى" wrapping does not make its tile taller than
                    // "Qibla"'s and a row of tiles stays one height.
                    .lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(AppSpacing.lg)
            .appGlass(tint: shortcut.tint, radius: AppRadius.lg)
            .contentShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
        }
        .buttonStyle(.homeCard)
        .contextMenu { CustomizeMenuItem(edit: edit) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The shortcuts at an accessibility size: one glass card of rows, divided by hairlines.
///
/// One surface holding plain rows, never a glass row inside a glass card. The card is untinted
/// because it is a container, not a shortcut.
private struct ShortcutList: View {
    let shortcuts: [HomeShortcut]
    let open: (HomeShortcut) -> Void
    let edit: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(shortcuts, id: \.self) { shortcut in
                ShortcutRow(shortcut: shortcut, action: { open(shortcut) }, edit: edit)

                if shortcut != shortcuts.last {
                    Rectangle()
                        .fill(theme.separator)
                        .frame(height: 1)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, AppSpacing.lg)
        .appGlass(tint: .none, radius: AppRadius.lg)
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
            .padding(.vertical, AppSpacing.md)
            // A finger's target on iOS and a pointer's on the Mac, whatever the label's length.
            .frame(minHeight: AppBreakpoint.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.homeCard)
        .contextMenu { CustomizeMenuItem(edit: edit) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

#if DEBUG
/// Five, the default set plus the calendar — and with two columns, the D10 case: two, two, one
/// spanning.
private let previewShortcuts: [HomeShortcut] = [.morningEveningAdhkar, .tasbih, .qibla, .namesOfAllah, .islamicCalendar]

/// The section at a width, with the class Home would measure for it.
private struct ShortcutsPreview: View {
    let width: CGFloat
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var typeSize: DynamicTypeSize = .large
    var shortcuts: [HomeShortcut] = previewShortcuts
    var rendering: AppGlassRendering?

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
        .environment(\.appGlassRenderingOverride, rendering)
    }
}

#Preview("Compact, EN", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390)
}

#Preview("Compact, EN, dark", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390, scheme: .dark)
}

#Preview("Compact, AR", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390, language: .arabic)
}

#Preview("Compact, AR, dark", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390, language: .arabic, scheme: .dark)
}

/// Every shortcut there is. `HomeLayout` allows eight, but only six exist; `ShortcutGridTests`
/// covers seven and eight.
#Preview("Compact, all, AR", traits: .fixedLayout(width: 390, height: 460)) {
    ShortcutsPreview(width: 390, language: .arabic, shortcuts: HomeShortcut.allCases)
}

#Preview("Medium, EN", traits: .fixedLayout(width: 700, height: 300)) {
    ShortcutsPreview(width: 700)
}

#Preview("Medium, EN, dark", traits: .fixedLayout(width: 700, height: 300)) {
    ShortcutsPreview(width: 700, scheme: .dark)
}

#Preview("Medium, AR", traits: .fixedLayout(width: 700, height: 300)) {
    ShortcutsPreview(width: 700, language: .arabic)
}

#Preview("Medium, AR, dark", traits: .fixedLayout(width: 700, height: 300)) {
    ShortcutsPreview(width: 700, language: .arabic, scheme: .dark)
}

#Preview("Wide, EN", traits: .fixedLayout(width: 1100, height: 340)) {
    ShortcutsPreview(width: 1100)
}

#Preview("Wide, EN, dark", traits: .fixedLayout(width: 1100, height: 340)) {
    ShortcutsPreview(width: 1100, scheme: .dark)
}

#Preview("Wide, AR", traits: .fixedLayout(width: 1100, height: 340)) {
    ShortcutsPreview(width: 1100, language: .arabic)
}

#Preview("Wide, AR, dark", traits: .fixedLayout(width: 1100, height: 340)) {
    ShortcutsPreview(width: 1100, language: .arabic, scheme: .dark)
}

#Preview("Compact, AX5, AR", traits: .fixedLayout(width: 390, height: 900)) {
    ShortcutsPreview(width: 390, language: .arabic, typeSize: .accessibility5)
}

#Preview("Wide, AX5, AR", traits: .fixedLayout(width: 1100, height: 900)) {
    ShortcutsPreview(width: 1100, language: .arabic, typeSize: .accessibility5)
}

#Preview("Material, EN", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390, rendering: .material)
}

#Preview("Material, AR", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390, language: .arabic, rendering: .material)
}

#Preview("Solid, EN", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390, rendering: .solid)
}

#Preview("Solid, AR", traits: .fixedLayout(width: 390, height: 420)) {
    ShortcutsPreview(width: 390, language: .arabic, rendering: .solid)
}
#endif
