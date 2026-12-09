//
//  RecentActivitySection.swift
//  ThawabForGod
//

import SwiftUI

/// Where the user was, in each of the three things they can be in the middle of.
///
/// The section is drawn only when there is something in it; the caller decides that, because a
/// heading with nothing under it is worse than no heading at all. What it is given should be
/// `HomeViewModel.visibleRecentActivities`, which leaves out the Quran chip while the *Continue
/// reading* card is saying the same thing.
///
/// **Three shapes, by the width Home has** (redesign §4.4):
///
/// - **Compact:** a row of chips that scrolls sideways and **bleeds to both screen edges** (P9,
///   P17). The scroll view is widened by the page margin on each side and its content inset by
///   the same margin, so the first chip lines up with the cards above it while the row runs
///   under the screen edge — on the leading side once scrolled, on the trailing side always —
///   and the next chip is cut by the glass, not by an invisible wall 16 points in.
/// - **Medium:** the chips as an equal grid when all of them fit, and the bleeding scroller only
///   when they do not. Two or three chips in a scroller with nothing to scroll looked broken.
/// - **Wide:** a vertical list in a half-width card, a row per activity.
///
/// **On glass** (Addendum A, T18): each chip and each medium grid cell is its own surface at the
/// faint step; at wide the one list card is glass and its rows are not, because glass inside
/// glass is a smear. Progress is a ring with the count beside it (`ActivityProgressRing`).
struct RecentActivitySection: View {
    let items: [HomeViewModel.RecentActivityItem]
    let open: (AppRoute) -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.homeWidthClass) private var widthClass

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HomeSectionHeader(l10n.string(.homeSectionLastActivity))

            switch widthClass {
            case .compact:
                RecentActivityScroller(items: items, open: open, margin: margin)

            case .medium:
                ViewThatFits(in: .horizontal) {
                    RecentActivityGrid(items: items, open: open)
                    RecentActivityScroller(items: items, open: open, margin: margin)
                }

            case .wide:
                RecentActivityList(items: items, open: open)
            }
        }
    }

    /// Home's page margin, which is how far the scroller reaches past its own frame to meet the
    /// screen edge.
    private var margin: CGFloat { AppSpacing.homePageMargin(widthClass) }
}

// MARK: - The three shapes

/// The sideways row, bleeding to the screen edges.
private struct RecentActivityScroller: View {
    let items: [HomeViewModel.RecentActivityItem]
    let open: (AppRoute) -> Void
    let margin: CGFloat

    @ScaledMetric private var chipWidth: CGFloat = 168

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            // `.top` so the labels line up; the chips themselves stretch to match — see
            // `RecentActivityChip`'s frame. One glass effect for the row, not one per chip.
            AppGlassGroup(spacing: AppSpacing.md) {
                HStack(alignment: .top, spacing: AppSpacing.md) {
                    ForEach(items) { item in
                        RecentActivityChip(item: item, open: open)
                            .frame(width: chipWidth)
                    }
                }
            }
            // Room for the chips' hairlines at the top and bottom edge of the scroll view.
            .padding(.vertical, AppSpacing.xxs)
        }
        // The first chip starts at the page margin, in either reading direction…
        .contentMargins(.horizontal, margin, for: .scrollContent)
        .scrollClipDisabled()
        // …because the scroll view itself reaches out to the screen edges.
        .padding(.horizontal, -margin)
    }
}

/// Every chip on one row, sharing the width equally. Its ideal width is the chips' own, so
/// `ViewThatFits` falls back to the scroller exactly when they would be squeezed.
private struct RecentActivityGrid: View {
    let items: [HomeViewModel.RecentActivityItem]
    let open: (AppRoute) -> Void

    @ScaledMetric private var chipWidth: CGFloat = 168

    var body: some View {
        AppGlassGroup(spacing: AppSpacing.md) {
            HStack(alignment: .top, spacing: AppSpacing.md) {
                ForEach(items) { item in
                    RecentActivityChip(item: item, open: open)
                        .frame(minWidth: chipWidth, idealWidth: chipWidth, maxWidth: .infinity)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A row per activity in one glass card, for the half-width column at wide. The rows are plain.
private struct RecentActivityList: View {
    let items: [HomeViewModel.RecentActivityItem]
    let open: (AppRoute) -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        HomeCard(surface: .glass(.faint)) {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                ForEach(items) { item in
                    RecentActivityRow(item: item, open: open)

                    if item.id != items.last?.id {
                        Divider()
                            .overlay(theme.separator)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }
}

// MARK: - One activity

/// A chip: what it was, where it got to, and a ring for how far.
private struct RecentActivityChip: View {
    let item: HomeViewModel.RecentActivityItem
    let open: (AppRoute) -> Void

    var body: some View {
        Button {
            guard let route = item.activity.route else { return }
            open(route)
        } label: {
            RecentActivityDetails(item: item)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.md)
                // Equal heights across the row. Chips carry different amounts of text — a
                // chapter's name wraps where a dhikr's does not — and `maxHeight` inside an
                // `HStack` grows each one to the tallest, which keeps the row a row rather than a
                // skyline.
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .homeCardSurface(.glass(.faint))
                .contentShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
        }
        .buttonStyle(.homeCard)
        .recentActivityAccessibility(item)
    }
}

/// A list row: the same details, with the chevron a row that pushes carries.
private struct RecentActivityRow: View {
    let item: HomeViewModel.RecentActivityItem
    let open: (AppRoute) -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button {
            guard let route = item.activity.route else { return }
            open(route)
        } label: {
            HStack(spacing: AppSpacing.md) {
                RecentActivityDetails(item: item)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.forward")
                    .appFont(.footnote, weight: .semibold)
                    .foregroundStyle(theme.textSecondaryOnGlass)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.homeCard)
        .recentActivityAccessibility(item)
    }
}

/// The words and the ring, shared by the chip and the row.
///
/// **The count is said once** (P7). For the counted kinds — the adhkar and the tasbih — it sits
/// beside the ring and the place line carries the subject alone; the Quran keeps its verse line,
/// and its ring stands without a count, since "1 of 7" beside "Verse 1" would say the verse twice.
private struct RecentActivityDetails: View {
    let item: HomeViewModel.RecentActivityItem

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Label {
                Text(l10n.string(item.activity.kind.titleKey))
                    .appFont(.caption, weight: .semibold)
            } icon: {
                Image(systemName: item.activity.kind.symbol)
                    .appFont(.caption)
            }
            .foregroundStyle(theme.textSecondaryOnGlass)

            if let place = RecentActivityAccessibility.place(for: item, l10n: l10n) {
                Text(place)
                    .appFont(.subheadline, weight: .medium)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }

            if item.activity.fraction != nil {
                progress
            }
        }
    }

    /// The ring and, for a counted kind, the count beside it — stacked at an accessibility size,
    /// where the two side by side would squeeze the digits.
    @ViewBuilder
    private var progress: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(spacing: AppSpacing.sm))

        layout {
            ActivityProgressRing(value: item.activity.progressValue, total: item.activity.progressTotal)
                // The card's value says it. Left visible, the inner `ProgressView` is merged into
                // the combined element and its value read a second time after the card's.
                .accessibilityHidden(true)

            if Self.showsCount(item.activity.kind) {
                Text(ActivityProgressRing.accessibilityValue(
                    value: item.activity.progressValue,
                    total: item.activity.progressTotal,
                    l10n: l10n
                ))
                .appFont(.footnote, weight: .medium)
                .monospacedDigit()
                .foregroundStyle(theme.textSecondaryOnGlass)
                // The card's value already says it; the label must not say it again.
                .accessibilityHidden(true)
            }
        }
    }

    /// Whether the count is drawn beside the ring: for the counted kinds, not for the Quran,
    /// whose verse line already says where the reader is.
    static func showsCount(_ kind: ActivityKind) -> Bool {
        switch kind {
        case .quran: false
        case .adhkar, .tasbih: true
        }
    }
}

// MARK: - VoiceOver

/// What VoiceOver reads for one Recent activity card: **one element**, read once.
///
/// The label is the kind and the place line — "Adhkar, Morning and evening" — and the value is the
/// count, "8 of 24", so the count is said once and after the words it counts (P7). Built here as
/// strings rather than left to `.combine`, because a combined label is whatever the children
/// happen to say, and a nested `ProgressView` used to add its own value after the card's.
enum RecentActivityAccessibility {
    /// "Adhkar, Morning and evening"; the kind alone when there is no place line.
    static func label(for item: HomeViewModel.RecentActivityItem, l10n: LocalizationManager) -> String {
        let kind = l10n.string(item.activity.kind.titleKey)
        guard let place = place(for: item, l10n: l10n) else { return kind }
        return l10n.string(.homeActivityAccessibilityLabel, kind, place)
    }

    /// "8 of 24" in the user's digits, or `nil` where no ring is drawn.
    static func value(for item: HomeViewModel.RecentActivityItem, l10n: LocalizationManager) -> String? {
        guard item.activity.fraction != nil else { return nil }
        return ActivityProgressRing.accessibilityValue(
            value: item.activity.progressValue,
            total: item.activity.progressTotal,
            l10n: l10n
        )
    }

    /// The one line that says where this got to, or `nil` for a counted kind with no subject —
    /// its count is beside the ring, and a line repeating it would say it twice.
    ///
    /// Assembled from parts rather than stored as a sentence: the name comes from the corpus, the
    /// numbers go through the digit formatter, and both are resolved now rather than when the
    /// activity was recorded. Joined by `homeActivityPlace` rather than interpolation (P19), so
    /// each language decides how the two halves sit.
    static func place(for item: HomeViewModel.RecentActivityItem, l10n: LocalizationManager) -> String? {
        switch item.activity.kind {
        case .quran:
            let verse = "\(l10n.string(.quranVerseLabel)) \(l10n.string(item.activity.progressValue, grouped: false))"
            guard let subject = item.subject else { return verse }
            return l10n.string(.homeActivityPlace, subject, verse)
        case .adhkar, .tasbih:
            return item.subject
        }
    }
}

private extension View {
    /// One element with the button trait, labelled and valued by `RecentActivityAccessibility`.
    ///
    /// `.combine`, so the element is the button itself and keeps its action — `.ignore` wrapped
    /// the button in a second element. The explicit label and value replace whatever the children
    /// would have said, and the ring and the count are hidden where they are drawn.
    func recentActivityAccessibility(_ item: HomeViewModel.RecentActivityItem) -> some View {
        modifier(RecentActivityAccessibilityModifier(item: item))
    }
}

private struct RecentActivityAccessibilityModifier: ViewModifier {
    let item: HomeViewModel.RecentActivityItem

    @Environment(LocalizationManager.self) private var l10n

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .combine)
            .accessibilityLabel(RecentActivityAccessibility.label(for: item, l10n: l10n))
            .accessibilityValue(RecentActivityAccessibility.value(for: item, l10n: l10n) ?? "")
            .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Previews

#if DEBUG
private struct RecentActivityPreview: View {
    let width: CGFloat
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var typeSize: DynamicTypeSize = .large
    var rendering: AppGlassRendering?

    var body: some View {
        let widthClass = AppBreakpoint.homeWidthClass(width: width, isAccessibilitySize: typeSize.isAccessibilitySize)
        let items = HomePreviewMatrix.model(language: language).0.recentActivities

        HomeComponentPreview(widthClass: widthClass, language: language, scheme: scheme, typeSize: typeSize) { _ in
            if widthClass == .wide {
                // Half the page, as the flow layout deals it.
                HStack(alignment: .top, spacing: HomeFlowPlan.cardGap(widthClass)) {
                    Color.clear
                    RecentActivitySection(items: items, open: { _ in })
                }
            } else {
                RecentActivitySection(items: items, open: { _ in })
            }
        }
        .environment(\.appGlassRenderingOverride, rendering)
    }
}

#Preview("Compact, EN", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390)
}

#Preview("Compact, AR", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390, language: .arabic)
}

#Preview("Compact, AR, dark", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390, language: .arabic, scheme: .dark)
}

#Preview("Medium, EN", traits: .fixedLayout(width: 700, height: 240)) {
    RecentActivityPreview(width: 700)
}

#Preview("Medium, AR", traits: .fixedLayout(width: 700, height: 240)) {
    RecentActivityPreview(width: 700, language: .arabic)
}

#Preview("Wide, EN", traits: .fixedLayout(width: 1100, height: 360)) {
    RecentActivityPreview(width: 1100)
}

#Preview("Wide, AR", traits: .fixedLayout(width: 1100, height: 360)) {
    RecentActivityPreview(width: 1100, language: .arabic)
}

#Preview("Compact, EN, dark", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390, scheme: .dark)
}

#Preview("Medium, EN, dark", traits: .fixedLayout(width: 700, height: 240)) {
    RecentActivityPreview(width: 700, scheme: .dark)
}

#Preview("Medium, AR, dark", traits: .fixedLayout(width: 700, height: 240)) {
    RecentActivityPreview(width: 700, language: .arabic, scheme: .dark)
}

#Preview("Wide, EN, dark", traits: .fixedLayout(width: 1100, height: 360)) {
    RecentActivityPreview(width: 1100, scheme: .dark)
}

#Preview("Wide, AR, dark", traits: .fixedLayout(width: 1100, height: 360)) {
    RecentActivityPreview(width: 1100, language: .arabic, scheme: .dark)
}

#Preview("Compact, AX5, AR", traits: .fixedLayout(width: 390, height: 900)) {
    RecentActivityPreview(width: 390, language: .arabic, typeSize: .accessibility5)
}

#Preview("Material, EN", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390, rendering: .material)
}

#Preview("Material, AR", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390, language: .arabic, rendering: .material)
}

#Preview("Solid, EN", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390, rendering: .solid)
}

#Preview("Solid, AR", traits: .fixedLayout(width: 390, height: 240)) {
    RecentActivityPreview(width: 390, language: .arabic, rendering: .solid)
}
#endif
