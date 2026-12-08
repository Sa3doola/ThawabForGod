//
//  HomeView.swift
//  ThawabForGod
//

import SwiftUI
import TipKit

/// Home: a header, and then whatever the user has arranged below it.
///
/// **The stack is data, not code.** The order and the membership come from `HomeLayout`, which
/// the user edits in the customization screen, so this view iterates a list of kinds and switches
/// over it rather than hard-coding a sequence of cards. That is what makes adding a section a new
/// case here plus a case in the enum — and what makes hiding one a preference rather than a
/// branch.
///
/// The `switch` is a `@ViewBuilder`, never `AnyView`: the branches have different types and that
/// is fine, because SwiftUI's builder is built for exactly this and erasing them would throw away
/// the identity that keeps each section's state across a redraw.
///
/// **One measurement decides the arrangement** (PLAN §3.7). Home reads its own width — the detail
/// column on iPad and Mac, the screen on iPhone — with `onGeometryChange`, keeps it in `@State`,
/// and derives a `HomeWidthClass` from it. Nothing caches a width anywhere else, and the size
/// class is never consulted. A resize is the same event whether it is a rotation, a fold, a Split
/// View or a Mac window being dragged, and it snaps: no animation goes around the class.
///
/// **A resize never restarts anything.** `HomeFlowLayout` is one layout type at every width, so
/// every card keeps its identity; and the ticking `.task` hangs off this view, whose identity
/// does not depend on the width.
struct HomeView: View {
    let viewModel: HomeViewModel

    /// Where a tap goes. A plain closure rather than a coordinator, because Home's sections open
    /// screens in three different tabs and a view that knew that would be a feature knowing the
    /// shape of the whole app — see `AppRoute`.
    let open: (AppRoute) -> Void

    /// Opens today's prayer times on Home's navigation stack.
    let showPrayerTimes: () -> Void

    /// Opens the screen where this stack is arranged.
    ///
    /// Separate from `open` because it is not a route: every `AppRoute` lands in some tab's own
    /// stack, and this one is pushed onto whichever stack Home happens to be in.
    let customize: () -> Void
    var showPrayerSettings: () -> Void = {}

    /// What the Islamic calendar card reads. The calendar screen's own view model, so the two
    /// cannot disagree about the date.
    let calendar: HijriCalendarViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.foldOverride) private var foldOverride

    /// Home's own width and, on a folding display, where its hinge is. The one measurement.
    @State private var measure = HomeMeasure()

    /// The section at the top of the viewport, so the reader's place survives a resize.
    @State private var scrollAnchor: HomeScrollAnchor?

    var body: some View {
        let override = foldOverride

        ScrollView {
            HomeFlowLayout(widthClass: widthClass, spacing: gap, hinge: flowHinge) {
                HomeHeader(viewModel: viewModel)
                    .homeReadingPosition(0, identifier: "home.header")
                    .id(HomeScrollAnchor.header)
                    .homeSpan(.full)

                ForEach(renderableSections, id: \.self) { kind in
                    section(for: kind)
                        .homeReadingPosition(readingPosition(of: kind), identifier: "home.section.\(kind.rawValue)")
                        .id(HomeScrollAnchor.section(kind))
                        .homeSpan(kind.span(in: widthClass))
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, margin)
            .padding(.vertical, AppSpacing.xl)
            .frame(maxWidth: maximumWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollPosition(id: $scrollAnchor, anchor: .top)
        .onGeometryChange(for: HomeMeasure.self) { proxy in
            HomeMeasure(width: proxy.size.width, hinge: Self.hinge(in: proxy, override: override))
        } action: { measured in
            measure = measured
        }
        // A section that stops drawing (hidden, or emptied) cannot be the anchor any more.
        .onChange(of: renderableSections) { previous, current in
            scrollAnchor = HomeFlowPlan.anchor(scrollAnchor, from: previous, to: current)
        }
        .environment(\.homeWidthClass, widthClass)
        .background(theme.background)
        // "Home", not "Prayer Times": the screen stopped being only prayer times when it became
        // a stack the user arranges, and the header's greeting is what titles it now.
        .navigationTitle(l10n.string(viewModel.greeting.labelKey))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: openCustomization) {
                    Label(l10n.string(.homeCustomizeTitle), systemImage: "slider.horizontal.3")
                }
                .popoverTip(HomeCustomizeTip(
                    titleText: l10n.string(.tipHomeCustomizeTitle),
                    messageText: l10n.string(.tipHomeCustomizeMessage)
                ))
                .accessibilityIdentifier("home.customize")
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #else
        .navigationSubtitle(l10n.dateString(viewModel.currentDate, in: viewModel.timeZone))
        #endif
        // Structured concurrency does the lifecycle work: SwiftUI cancels this when the
        // screen disappears, which stops the ticking loop inside `start()`.
        .task {
            #if DEBUG
            guard !viewModel.isPreviewSeeded else { return }
            #endif
            await viewModel.start()
        }
        // Settings can change the calculation method while this screen is still alive behind
        // it. The ticking loop would not notice — it only recomputes when a prayer arrives —
        // so the change is watched here and the times are recomputed on the spot.
        .onChange(of: viewModel.config) { viewModel.refresh() }
        // A phone that was locked overnight comes back to a card built before midnight. The
        // heartbeat notices that too — see `tick()` — but only on its next beat, and returning
        // to a stale screen for a second is exactly the moment somebody looks at it.
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            viewModel.refresh()
        }
    }

    // MARK: The arrangement

    private var widthClass: HomeWidthClass {
        AppBreakpoint.homeWidthClass(width: measure.width, isAccessibilitySize: typeSize.isAccessibilitySize)
    }

    private var margin: CGFloat { AppSpacing.homePageMargin(widthClass) }

    private var gap: CGFloat { HomeFlowPlan.cardGap(widthClass) }

    private var maximumWidth: CGFloat? {
        HomeFlowPlan.maximumContentWidth(widthClass, isAccessibilitySize: typeSize.isAccessibilitySize)
    }

    /// The hinge, moved from Home's coordinates into the flow's: the flow starts a page margin in
    /// from Home's leading edge, plus whatever centring the content cap leaves either side.
    private var flowHinge: HomeFlowPlan.Hinge? {
        guard let hinge = measure.hinge, widthClass != .compact else { return nil }

        let available = max(0, measure.width - 2 * margin)
        let content = maximumWidth.map { min($0, available) } ?? available
        let inset = (measure.width - content) / 2
        return HomeFlowPlan.Hinge(center: hinge.center - inset, width: hinge.width)
    }

    /// A folding display's active hinge, read with **Home's own** proxy, so it comes back measured
    /// from Home's leading edge (PLAN §3.4). Home is `FoldGeometry`'s second caller, after the
    /// Mushaf pager. Only a hinge with a gutter counts: a display lying flat has no seam to avoid.
    private static func hinge(in proxy: GeometryProxy, override: FoldGeometry.DebugOverride?) -> HomeFlowPlan.Hinge? {
        guard let fold = FoldGeometry.resolve(in: proxy, override: override), fold.gutterWidth > 0 else {
            return nil
        }
        return HomeFlowPlan.Hinge(center: fold.leadingWidth + fold.gutterWidth / 2, width: fold.gutterWidth)
    }

    /// The arrangement, minus the sections that would draw nothing.
    ///
    /// Two sections are conditional on having something to say — "continue reading" before
    /// anything has been read, recent activity before anything has been done. In one column an
    /// empty one costs nothing, but beside another card it costs a hole, and an empty section as a
    /// child of the flow would still be counted for pairing and dealing. So emptiness is resolved
    /// here, once, before `HomeFlowPlan` plans anything.
    ///
    /// The conditions are the same ones `section(for:)` applies; they are stated twice because the
    /// alternative is a layout that has to build a view to find out it is empty.
    private var renderableSections: [HomeSectionKind] {
        viewModel.sections.filter { kind in
            switch kind {
            case .continueReading: viewModel.continueReading != nil
            case .lastActivity: !viewModel.recentActivities.isEmpty
            default: true
            }
        }
    }

    /// Where a section is read, counting the date row as 0 and the hero as 1.
    private func readingPosition(of kind: HomeSectionKind) -> Int {
        (renderableSections.firstIndex(of: kind) ?? renderableSections.count) + 1
    }

    /// One section of the stack.
    ///
    /// Every case of `HomeSectionKind` is answered here, including the reserved ones — which are
    /// filtered out of `viewModel.sections` by `isAvailable` before they ever reach this, so
    /// those branches are unreachable rather than merely unused.
    @ViewBuilder
    private func section(for kind: HomeSectionKind) -> some View {
        switch kind {
        case .nextPrayer:
            nextPrayer

        case .continueReading:
            // `renderableSections` already drops the section while this is `nil`.
            if let reading = viewModel.continueReading {
                ContinueReadingSection(reading: reading, open: open)
            }

        case .shortcuts:
            ShortcutsSection(
                shortcuts: viewModel.shortcuts,
                open: open,
                edit: openCustomization
            )

        case .lastActivity:
            // Absent, not empty. A user who has done none of the three sees no heading rather
            // than a heading with nothing under it — the same rule "continue reading" follows.
            if !viewModel.recentActivities.isEmpty {
                RecentActivitySection(items: viewModel.recentActivities, open: open)
            }

        case .islamicCalendar:
            IslamicCalendarSection(calendar: calendar, day: viewModel.currentDate, open: open)

        case .ayahOfDay, .hadithOfDay, .duaOfDay:
            EmptyView()
        }
    }

    /// The pinned card, which is the one section with a loading and a failure state of its own —
    /// everything else on this screen either has something to show or is absent.
    @ViewBuilder
    private var nextPrayer: some View {
        switch viewModel.phase {
        case .loading:
            PrayerHeroPlaceholder()

        case .ready(let state):
            NextPrayerCard(viewModel: viewModel, state: state, open: showPrayerTimes)

        case .unavailable:
            HomeCard {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    Text(l10n.string(.prayerTimesUnavailable))
                        .appFont(.headline)
                        .foregroundStyle(theme.textPrimary)
                    Text(l10n.string(.prayerTimesUnavailableHint))
                        .appFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                    Button(l10n.string(.prayerSettingsTitle), action: showPrayerSettings)
                        .accessibilityIdentifier("home.prayerSettings")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func openCustomization() {
        HomeCustomizeTip(titleText: "", messageText: "").invalidate(reason: .actionPerformed)
        customize()
    }
}

private extension View {
    /// Groups one of the flow's children for VoiceOver and fixes its place in the reading order.
    ///
    /// **Why.** `HomeFlowLayout` places its children in source order, but SwiftUI did not read them
    /// in that order: with the sections' elements loose in the scroll view, it ordered them by
    /// where they are drawn. In one column the two agree. At wide the sections are dealt into two
    /// columns, and a short card in the right column sits above a taller one in the left — so
    /// Recent activity's heading, fourth in the reader's order, was read before the calendar,
    /// third, and its rows after it (found by T13's UI test on an iPad in landscape).
    ///
    /// Making each child a container keeps its elements together, and on iOS 18 that alone put
    /// the containers back in source order. That ordering is SwiftUI's and undocumented, so the
    /// rank is stated as well: a higher priority is read first, hence the negation. T13 checked
    /// that the priority is what decides — inverted, it reverses the page.
    ///
    /// The identifier is on the container, after `.contain`, so it names the section and is not
    /// inherited by the controls inside it.
    func homeReadingPosition(_ position: Int, identifier: String) -> some View {
        accessibilityElement(children: .contain)
            .accessibilitySortPriority(-Double(position))
            .accessibilityIdentifier(identifier)
    }
}

/// What Home measured of itself: its width, and where a folding display's hinge runs through it.
/// One value, so a fold and a resize arrive together and the class and the gutter never disagree.
nonisolated private struct HomeMeasure: Equatable {
    var width: CGFloat = 0
    var hinge: HomeFlowPlan.Hinge?
}

/// Keeps the hero's blocks in place while local prayer computation finishes.
private struct PrayerHeroPlaceholder: View {
    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.homeWidthClass) private var widthClass

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xl) {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                Text(l10n.string(.homeLocationFallback))
                    .appFont(.callout)
                Text(l10n.string(.prayerTimesLoading))
                    .appFont(.display)
                Text(l10n.string(.prayerTimesLoading))
                    .appFont(.title2)
            }
            HStack(spacing: AppSpacing.sm) {
                ForEach(0..<6, id: \.self) { _ in
                    Text(l10n.string(.prayerTimesLoading))
                        .appFont(.caption)
                        .frame(maxWidth: .infinity)
                }
            }
            Text(l10n.string(.prayerTimesLoading))
                .appFont(.callout)
        }
        .redacted(reason: .placeholder)
        .foregroundStyle(.white)
        .padding(HomeCard<EmptyView>.padding(for: widthClass))
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(
            minHeight: widthClass == .wide
                ? AppSpacing.xxxl * 6
                : AppSpacing.xxxl * 7 + AppSpacing.xl,
            alignment: .topLeading
        )
        .background { DayRampBackground(stop: DayRamp.stop(for: .fajr), showsGlow: false) }
        .clipShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
        .accessibilityLabel(l10n.string(.prayerTimesLoading))
    }
}

#if DEBUG
#Preview("Compact · English", traits: .fixedLayout(width: 390, height: 900)) {
    HomePreviewMatrix.variants(width: 390)
}
#Preview("Compact · Arabic", traits: .fixedLayout(width: 390, height: 900)) {
    HomePreviewMatrix.variants(width: 390, language: .arabic)
}
#Preview("Compact · dark Arabic", traits: .fixedLayout(width: 390, height: 900)) {
    HomePreviewMatrix.variants(width: 390, language: .arabic, scheme: .dark)
}
#Preview("Medium · English", traits: .fixedLayout(width: 700, height: 900)) {
    HomePreviewMatrix.variants(width: 700)
}
#Preview("Medium · Arabic", traits: .fixedLayout(width: 700, height: 900)) {
    HomePreviewMatrix.variants(width: 700, language: .arabic)
}
#Preview("Wide · English", traits: .fixedLayout(width: 1100, height: 900)) {
    HomePreviewMatrix.variants(width: 1100)
}
#Preview("Wide · Arabic", traits: .fixedLayout(width: 1100, height: 900)) {
    HomePreviewMatrix.variants(width: 1100, language: .arabic)
}
#Preview("After Isha", traits: .fixedLayout(width: 390, height: 900)) {
    HomePreviewMatrix.variants(width: 390, moment: .afterIsha)
}
#Preview("Unavailable", traits: .fixedLayout(width: 390, height: 900)) {
    HomePreviewMatrix.variants(width: 390, moment: .unavailable)
}
#Preview("No city", traits: .fixedLayout(width: 390, height: 900)) {
    HomePreviewMatrix.variants(width: 390, hasCity: false)
}

// The fold (PLAN §3.4), through the DEBUG override: a 24-point hinge at the middle of Home. At 626
// the pair's gutter sits on it; at 890 the two columns divide on it. In Arabic the hinge is
// measured from the right, so the gutter lands in the same place.
#Preview("Fold 626 · English", traits: .fixedLayout(width: 626, height: 900)) {
    HomePreviewMatrix.variants(width: 626)
        .environment(\.foldOverride, HomeFoldPreview.centred)
}
#Preview("Fold 626 · Arabic", traits: .fixedLayout(width: 626, height: 900)) {
    HomePreviewMatrix.variants(width: 626, language: .arabic)
        .environment(\.foldOverride, HomeFoldPreview.centred)
}
#Preview("Fold 890 · English", traits: .fixedLayout(width: 890, height: 900)) {
    HomePreviewMatrix.variants(width: 890)
        .environment(\.foldOverride, HomeFoldPreview.centred)
}
#Preview("Fold 890 · Arabic", traits: .fixedLayout(width: 890, height: 900)) {
    HomePreviewMatrix.variants(width: 890, language: .arabic)
        .environment(\.foldOverride, HomeFoldPreview.centred)
}
// A hinge that would leave a column under 240 points: no gutter, the pair splits evenly.
#Preview("Fold 626 · off-centre, even split", traits: .fixedLayout(width: 626, height: 900)) {
    HomePreviewMatrix.variants(width: 626)
        .environment(\.foldOverride, HomeFoldPreview.offCentre)
}

private enum HomeFoldPreview {
    static let centred = FoldGeometry.DebugOverride(axis: .vertical, argument: "0.5,24")
    static let offCentre = FoldGeometry.DebugOverride(axis: .vertical, argument: "0.3,24")
}
#endif
