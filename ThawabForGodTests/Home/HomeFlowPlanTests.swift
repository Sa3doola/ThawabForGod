//
//  HomeFlowPlanTests.swift
//  ThawabForGodTests
//

import CoreGraphics // CGFloat; MEMBER_IMPORT_VISIBILITY means it is not re-exported
import Foundation
import Testing
#if os(iOS)
import SwiftUI // the hosted resize test
import UIKit
#endif
@testable import ThawabForGod

/// `HomeFlowPlan` is every decision `HomeFlowLayout` makes, so the layout's behaviour is pinned
/// here without a view: which cards pair, which share a column, where the columns divide, and
/// where the reader's place goes when a section disappears.
struct HomeFlowPlanTests {

    private typealias Block = HomeFlowPlan.Block

    /// The spans `HomeView` would hand the flow — the date row, then the user's sections — after
    /// the empty sections have been dropped.
    private func spans(_ kinds: [HomeSectionKind], in widthClass: HomeWidthClass) -> [HomeSectionSpan] {
        [.full] + kinds.map { $0.span(in: widthClass) }
    }

    private let defaultOrder: [HomeSectionKind] = HomeLayout.default.visibleSections

    // MARK: Compact

    @Test func compactPutsEverythingInOneColumn() {
        let blocks = HomeFlowPlan.blocks(for: spans(defaultOrder, in: .compact), in: .compact)

        #expect(blocks == (0...defaultOrder.count).map(Block.full))
    }

    /// Even if a child claims half, a phone has one column.
    @Test func compactIgnoresAHalfSpan() {
        #expect(HomeFlowPlan.blocks(for: [.half, .half], in: .compact) == [.full(0), .full(1)])
    }

    // MARK: Medium

    /// The default order (D3) puts the two short cards side by side: they pair.
    @Test func mediumPairsTheTwoShortCardsInTheDefaultOrder() {
        // header, nextPrayer, shortcuts, continueReading, islamicCalendar, lastActivity
        let blocks = HomeFlowPlan.blocks(for: spans(defaultOrder, in: .medium), in: .medium)

        #expect(blocks == [.full(0), .full(1), .full(2), .pair(3, 4), .full(5)])
    }

    /// The old default order, as a stored arrangement keeps it: recent activity between the two
    /// short cards. They are not adjacent, so neither pairs — the order is never changed to make
    /// a pair.
    @Test func mediumPairsOnlyAdjacentHalvesAndNeverReorders() {
        let stored: [HomeSectionKind] = [.nextPrayer, .shortcuts, .continueReading, .lastActivity, .islamicCalendar]
        let blocks = HomeFlowPlan.blocks(for: spans(stored, in: .medium), in: .medium)

        #expect(blocks == [.full(0), .full(1), .full(2), .full(3), .full(4), .full(5)])
    }

    /// Three halves in a row: the first two pair and the third spans, rather than reaching past
    /// the pair for a partner.
    @Test func mediumPairsGreedilyFromTheTop() {
        let blocks = HomeFlowPlan.blocks(for: [.full, .half, .half, .half, .full], in: .medium)

        #expect(blocks == [.full(0), .pair(1, 2), .full(3), .full(4)])
    }

    /// Every child is placed exactly once and in source order, which is what keeps VoiceOver's
    /// order equal to the user's order at every width.
    @Test(arguments: HomeWidthClass.allCases)
    func everyChildIsPlacedOnceInSourceOrder(widthClass: HomeWidthClass) {
        let input = spans(defaultOrder, in: widthClass)
        let placed = HomeFlowPlan.blocks(for: input, in: widthClass).flatMap { block -> [Int] in
            switch block {
            case .full(let index): [index]
            case .pair(let first, let second): [first, second]
            case .columns(let leading, let trailing): (leading + trailing).sorted()
            }
        }

        #expect(placed == Array(input.indices))
    }

    // MARK: Wide

    /// Everything below the hero is dealt by index: first leading, second trailing, and so on.
    @Test func wideDealsTheSectionsByIndex() {
        // header, nextPrayer, shortcuts, continueReading, islamicCalendar, lastActivity
        let blocks = HomeFlowPlan.blocks(for: spans(defaultOrder, in: .wide), in: .wide)

        #expect(blocks == [.full(0), .full(1), .columns(leading: [2, 4], trailing: [3, 5])])
    }

    /// The deal is stable: the same arrangement always lands in the same columns.
    @Test func wideDealsTheSameWayEveryTime() {
        let input = spans(defaultOrder, in: .wide)

        #expect(HomeFlowPlan.blocks(for: input, in: .wide) == HomeFlowPlan.blocks(for: input, in: .wide))
    }

    /// A lone half has no partner; it spans rather than leaving an empty column beside it.
    @Test func wideSpansALoneHalf() {
        #expect(HomeFlowPlan.blocks(for: [.full, .full, .half], in: .wide) == [.full(0), .full(1), .full(2)])
    }

    /// A full-width section between two runs ends the first run; each run is dealt on its own.
    @Test func aFullSectionClosesARun() {
        let blocks = HomeFlowPlan.blocks(for: [.half, .half, .full, .half, .half, .half], in: .wide)

        #expect(blocks == [
            .columns(leading: [0], trailing: [1]),
            .full(2),
            .columns(leading: [3, 5], trailing: [4]),
        ])
    }

    // MARK: Empty sections

    /// Emptiness is resolved before planning, so an empty continue-reading card cannot take a
    /// place in a pair and leave its partner beside a hole: with it gone, the calendar card has
    /// no adjacent half and spans.
    @Test func anEmptySectionIsDroppedBeforePlanning() {
        let renderable = defaultOrder.filter { $0 != .continueReading }
        let blocks = HomeFlowPlan.blocks(for: spans(renderable, in: .medium), in: .medium)

        #expect(blocks == [.full(0), .full(1), .full(2), .full(3), .full(4)])
    }

    // MARK: Spacing and measure

    @Test func theCardGapWidensOnlyAtWideWidth() {
        #expect(HomeFlowPlan.cardGap(.compact) == AppSpacing.lg)
        #expect(HomeFlowPlan.cardGap(.medium) == AppSpacing.lg)
        #expect(HomeFlowPlan.cardGap(.wide) == AppSpacing.xl)
    }

    @Test func onlyWideAndAccessibilitySizesCapTheContent() {
        #expect(HomeFlowPlan.maximumContentWidth(.compact, isAccessibilitySize: false) == nil)
        #expect(HomeFlowPlan.maximumContentWidth(.medium, isAccessibilitySize: false) == nil)
        #expect(HomeFlowPlan.maximumContentWidth(.wide, isAccessibilitySize: false) == AppBreakpoint.fourColumn)
        // An accessibility size is one centred column at any width.
        #expect(HomeFlowPlan.maximumContentWidth(.compact, isAccessibilitySize: true) == AppBreakpoint.contentMeasure)
    }

    // MARK: The fold

    /// What `HomeView` does before asking: the flow's width and leading inset for a Home this wide.
    private func flow(homeWidth: CGFloat) -> (width: CGFloat, inset: CGFloat, gap: CGFloat) {
        let widthClass = AppBreakpoint.homeWidthClass(width: homeWidth, isAccessibilitySize: false)
        let margin = AppSpacing.homePageMargin(widthClass)
        let available = homeWidth - 2 * margin
        let width = HomeFlowPlan.maximumContentWidth(widthClass, isAccessibilitySize: false)
            .map { min($0, available) } ?? available
        return (width, (homeWidth - width) / 2, HomeFlowPlan.cardGap(widthClass))
    }

    /// A 24-point hinge at the middle of the display, in Home's coordinates.
    private func hinge(at center: CGFloat) -> HomeFlowPlan.Hinge {
        HomeFlowPlan.Hinge(center: center, width: 24)
    }

    @Test func withoutAHingeTheColumnsSplitEvenly() {
        let split = HomeFlowPlan.columnSplit(contentWidth: 600, leadingInset: 24, gap: 16, hinge: nil)

        #expect(split == HomeFlowPlan.ColumnSplit(leading: 292, gap: 16, trailing: 292))
    }

    /// The unfolded Duo's 626-wide reading with the sidebar hidden (D2): Home is the whole display,
    /// medium, and the pair's gutter sits on the hinge.
    @Test func theGutterSitsOnTheHingeAt626() {
        let (width, inset, gap) = flow(homeWidth: 626)
        let split = HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: inset, gap: gap, hinge: hinge(at: 313))

        #expect(split.gap == 24)
        // The gutter's centre, back in Home's coordinates, is the hinge's.
        #expect(inset + split.leading + split.gap / 2 == 313)
        #expect(split.leading + split.gap + split.trailing == width)
    }

    /// The 890-wide reading with the sidebar hidden: wide, and the two columns divide on the hinge.
    @Test func theColumnsDivideOnTheHingeAt890() {
        let (width, inset, gap) = flow(homeWidth: 890)
        let split = HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: inset, gap: gap, hinge: hinge(at: 445))

        #expect(split.gap == 24)
        #expect(inset + split.leading + split.gap / 2 == 445)
        #expect(split.leading + split.gap + split.trailing == width)
    }

    /// The hinge is measured from the *leading* edge, which in Arabic is the right; an
    /// off-centre hinge therefore gives the same leading column in both directions — the layout
    /// mirrors it onto the right-hand side.
    @Test func aHingeIsReadFromTheLeadingEdgeInBothDirections() {
        let (width, inset, gap) = flow(homeWidth: 890)
        let fromLeading = HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: inset, gap: gap, hinge: hinge(at: 400))

        #expect(fromLeading.leading < fromLeading.trailing)
        #expect(inset + fromLeading.leading + fromLeading.gap / 2 == 400)
    }

    /// 890 with the sidebar shown: Home is 670 and medium, and the hinge, 445 from the window's
    /// leading edge, is 225 from Home's — it would leave a 189-point column, so the pair splits
    /// evenly instead.
    @Test func aHingeThatWouldLeaveANarrowColumnIsIgnoredAt890WithTheSidebar() {
        let (width, inset, gap) = flow(homeWidth: 670)
        let split = HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: inset, gap: gap, hinge: hinge(at: 225))

        #expect(split == HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: inset, gap: gap, hinge: nil))
    }

    /// A hinge outside Home — running through the sidebar — gives no gutter.
    @Test(arguments: [-93.0, 700.0])
    func aHingeOutsideHomeIsIgnored(center: CGFloat) {
        let (width, inset, gap) = flow(homeWidth: 626)
        let split = HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: inset, gap: gap, hinge: hinge(at: center))

        #expect(split == HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: inset, gap: gap, hinge: nil))
    }

    /// The narrowest column the hinge may leave is half of `cardsPair`; one point under it and
    /// the split goes back to even.
    @Test func theNarrowestColumnIsHalfOfCardsPair() {
        let narrowest = AppBreakpoint.cardsPair / 2
        let width: CGFloat = 600
        let atLimit = HomeFlowPlan.columnSplit(
            contentWidth: width, leadingInset: 0, gap: 16, hinge: hinge(at: narrowest + 12)
        )
        let under = HomeFlowPlan.columnSplit(
            contentWidth: width, leadingInset: 0, gap: 16, hinge: hinge(at: narrowest + 11)
        )

        #expect(atLimit.leading == narrowest)
        #expect(under == HomeFlowPlan.columnSplit(contentWidth: width, leadingInset: 0, gap: 16, hinge: nil))
    }

    // MARK: The scroll anchor (§3.7 rule 4)

    private let drawn: [HomeSectionKind] = [.nextPrayer, .shortcuts, .continueReading, .islamicCalendar, .lastActivity]

    @Test func anAnchorStillOnScreenStays() {
        let current = drawn.filter { $0 != .continueReading }

        #expect(HomeFlowPlan.anchor(.section(.lastActivity), from: drawn, to: current) == .section(.lastActivity))
        #expect(HomeFlowPlan.anchor(.header, from: drawn, to: current) == .header)
        #expect(HomeFlowPlan.anchor(nil, from: drawn, to: current) == nil)
    }

    /// Continue reading empties: the reader's place moves to the next section in their order.
    @Test func aDisappearingAnchorMovesToTheNextSection() {
        let current = drawn.filter { $0 != .continueReading }

        #expect(HomeFlowPlan.anchor(.section(.continueReading), from: drawn, to: current) == .section(.islamicCalendar))
    }

    /// The next section is gone too: it moves on past it rather than stopping at a hole.
    @Test func itSkipsSectionsThatAreAlsoGone() {
        let current = drawn.filter { $0 != .continueReading && $0 != .islamicCalendar }

        #expect(HomeFlowPlan.anchor(.section(.continueReading), from: drawn, to: current) == .section(.lastActivity))
    }

    /// The last section is hidden: there is nothing after it, so the previous one.
    @Test func withNothingAfterItTheAnchorMovesToThePreviousSection() {
        let current = drawn.filter { $0 != .lastActivity }

        #expect(HomeFlowPlan.anchor(.section(.lastActivity), from: drawn, to: current) == .section(.islamicCalendar))
    }

    /// The last resort is the hero, which is pinned and never disappears.
    @Test func asALastResortTheAnchorIsTheHero() {
        #expect(HomeFlowPlan.anchor(.section(.lastActivity), from: [.lastActivity], to: []) == .section(.nextPrayer))
        #expect(HomeFlowPlan.anchor(.section(.lastActivity), from: [], to: []) == .section(.nextPrayer))
    }
}

#if os(iOS)
/// A resize is a new width and nothing else (§3.7 rule 5): the ticking `.task` hangs off
/// `HomeView`, whose identity does not depend on the width, so a resize from compact to wide must
/// not start the view model a second time. `start()` donates one Home opening per run, so the
/// tip spy's count is the count of `start()` calls.
@MainActor
struct HomeResizeTests {

    @Test(.timeLimit(.minutes(1)))
    func resizingHomeDoesNotRestartItsTask() async throws {
        let store = InMemorySettingsStore()
        let tips = SpyHomeTipReporter()
        let today = PrayerTimeFixtures.day(2026, 6, 15)
        let clock = TestClock(PrayerTimeFixtures.instant(today, hour: 13))
        let model = HomeViewModel(
            useCase: GetPrayerScheduleUseCase(
                repository: PrayerTimeFixtures.repository(days: [today, PrayerTimeFixtures.day(2026, 6, 16)]),
                calendar: PrayerTimeFixtures.calendar
            ),
            getLayout: HomeLayoutFixtures.getLayout(store),
            coordinates: .makkah,
            hijriDates: StubHijriDateService(),
            calculation: CalculationSettings(config: .default, settingsStore: store),
            tips: tips,
            clock: clock,
            calendar: PrayerTimeFixtures.calendar
        )
        let localization = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .english
        )
        let root = NavigationStack {
            HomeView(
                viewModel: model, open: { _ in }, showPrayerTimes: {}, customize: {},
                calendar: .testing(store: store)
            )
        }
        .themed(ThemeManager(settingsStore: store))
        .localized(localization)

        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 900)
        let host = UIHostingController(rootView: root)
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        while tips.opens == 0 || !clock.isTicking {
            try await Task.sleep(for: .milliseconds(10))
        }

        // Compact → wide → medium: two class changes.
        for width: CGFloat in [1_100, 700] {
            window.frame.size.width = width
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(200))
        }

        #expect(tips.opens == 1)
        #expect(clock.isTicking)
    }
}
#endif
