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
            // `RecentActivityChip`'s frame.
            HStack(alignment: .top, spacing: AppSpacing.md) {
                ForEach(items) { item in
                    RecentActivityChip(item: item, open: open)
                        .frame(width: chipWidth)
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
        HStack(alignment: .top, spacing: AppSpacing.md) {
            ForEach(items) { item in
                RecentActivityChip(item: item, open: open)
                    .frame(minWidth: chipWidth, idealWidth: chipWidth, maxWidth: .infinity)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A row per activity in one card, for the half-width column at wide.
private struct RecentActivityList: View {
    let items: [HomeViewModel.RecentActivityItem]
    let open: (AppRoute) -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        HomeCard {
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

/// A chip: what it was, where it got to, and a bar for how far.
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
                .appCard()
                .contentShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
        }
        .buttonStyle(.homeCard)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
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
                    .foregroundStyle(theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.homeCard)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The words and the bar, shared by the chip and the row.
private struct RecentActivityDetails: View {
    let item: HomeViewModel.RecentActivityItem

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Label {
                Text(l10n.string(item.activity.kind.titleKey))
                    .appFont(.caption, weight: .semibold)
            } icon: {
                Image(systemName: item.activity.kind.symbol)
                    .appFont(.caption)
            }
            .foregroundStyle(theme.textSecondary)

            Text(place)
                .appFont(.subheadline, weight: .medium)
                .foregroundStyle(theme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            if let fraction = item.activity.fraction {
                ProgressView(value: fraction)
                    .progressViewStyle(.linear)
                    .tint(theme.accent)
            }
        }
    }

    /// The one line that says where this got to.
    ///
    /// Assembled from parts rather than stored as a sentence: the name comes from the corpus, the
    /// numbers go through the digit formatter, and both are resolved now rather than when the
    /// activity was recorded. Joined by `homeActivityPlace` rather than interpolation (P19), so
    /// each language decides how the two halves sit.
    private var place: String {
        let detail: String = switch item.activity.kind {
        case .quran:
            "\(l10n.string(.quranVerseLabel)) \(l10n.string(item.activity.progressValue, grouped: false))"
        case .adhkar, .tasbih:
            counted
        }

        guard let subject = item.subject else { return detail }
        return l10n.string(.homeActivityPlace, subject, detail)
    }

    /// `7 / 28` in English and `٧ من ٢٨` in Arabic, in the user's digits and isolated from the
    /// paragraph's direction.
    private var counted: String {
        let value = l10n.string(item.activity.progressValue, grouped: false)
        let total = l10n.string(item.activity.progressTotal, grouped: false)
        return l10n.string(.activityProgress, value, total)
    }
}

// MARK: - Previews

#if DEBUG
private struct RecentActivityPreview: View {
    let width: CGFloat
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var typeSize: DynamicTypeSize = .large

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
#endif
