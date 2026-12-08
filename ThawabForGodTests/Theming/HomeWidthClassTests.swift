//
//  HomeWidthClassTests.swift
//  ThawabForGodTests
//

import CoreGraphics // CGFloat; MEMBER_IMPORT_VISIBILITY means it is not re-exported
import Testing
@testable import ThawabForGod

/// Which of Home's three arrangements each real context lands in — one test per row of the table
/// in `docs/redesign/home/PLAN.md` §3.1.
///
/// **The rows are devices, not probes of the thresholds.** What is pinned is *which tier a screen
/// lands in*, so that correcting `homeWide` or `cardsPair` fails as "iPad mini moved tier" rather
/// than as "a number changed". Where a sidebar applies, every row is checked at the three widths
/// `MainSplitView` allows it — 180, 220 (ideal) and 320 — because Home measures the detail column
/// it is actually given and the reader can drag the sidebar anywhere in that range.
struct HomeWidthClassTests {

    /// `MainSplitView`'s `navigationSplitViewColumnWidth(min:ideal:max:)`.
    static let sidebarWidths: [CGFloat] = [180, 220, 320]

    private func homeClass(_ width: CGFloat, ax: Bool = false) -> HomeWidthClass {
        AppBreakpoint.homeWidthClass(width: width, isAccessibilitySize: ax)
    }

    /// The width Home gets beside a sidebar of each allowed width.
    private func besideSidebar(window: CGFloat) -> [HomeWidthClass] {
        Self.sidebarWidths.map { homeClass(window - $0) }
    }

    // MARK: The boundaries

    @Test func theBoundariesAreInclusiveAtTheirOwnNumber() {
        #expect(homeClass(479.9) == .compact)
        #expect(homeClass(480) == .medium)
        #expect(homeClass(859.9) == .medium)
        #expect(homeClass(860) == .wide)
    }

    @Test func theWideLineSitsBetweenTheGridsAndTheFourthColumn() {
        #expect(AppBreakpoint.cardsPair < AppBreakpoint.homeWide)
        #expect(AppBreakpoint.grids < AppBreakpoint.homeWide)
        #expect(AppBreakpoint.homeWide < AppBreakpoint.fourColumn)
    }

    // MARK: Tab-bar contexts — Home is the whole width

    @Test(arguments: [375.0, 393.0, 402.0, 440.0])
    func iPhonePortraitIsCompact(width: CGFloat) {
        #expect(homeClass(width) == .compact)
    }

    @Test func duoCoverIsCompactFourteenBelowTheLine() {
        let cover = AppBreakpointDuoTests.coverWidth
        #expect(homeClass(cover) == .compact)
        #expect(AppBreakpoint.cardsPair - cover == 14)
    }

    @Test(arguments: [320.0, 375.0, 410.0])
    func iPadSlideOverAndNarrowSplitsAreCompact(width: CGFloat) {
        #expect(homeClass(width) == .compact)
    }

    /// The largest iPhone in landscape, safe areas taken off, is about 832 — and stays medium,
    /// 28 points under the wide line. The smallest is about 620.
    @Test func iPhoneLandscapeIsMediumUpToTheLargestPhone() {
        #expect(homeClass(620) == .medium)
        #expect(homeClass(832) == .medium)
        #expect(AppBreakpoint.homeWide - 832 == 28)
    }

    @Test(arguments: [590.0, 683.0])
    func iPadHalfSplitInLandscapeIsMedium(width: CGFloat) {
        #expect(homeClass(width) == .medium)
    }

    // MARK: Sidebar contexts — Home is the detail column

    /// The 626-wide reading of the unfolded Duo, with the sidebar showing, is a phone at every
    /// sidebar width. That is the case D2 exists for: below a 700-point window the sidebar starts
    /// hidden (`AppBreakpoint.sidebarStartsVisible`), and then Home gets all 626 and is medium.
    @Test func duoUnfoldedShortReadingIsCompactBesideASidebarAndMediumWithout() {
        let window = AppBreakpointDuoTests.innerShortEdge
        #expect(besideSidebar(window: window) == [.compact, .compact, .compact])
        #expect(homeClass(window) == .medium)
    }

    @Test func duoUnfoldedLongReadingIsMediumAtEverySidebarWidth() {
        let window = AppBreakpointDuoTests.innerLongEdge
        #expect(besideSidebar(window: window) == [.medium, .medium, .medium])
    }

    /// iPad portrait, full screen: medium beside an ordinary sidebar. An iPad mini with the
    /// sidebar dragged to its 320 maximum leaves Home 424 points, which is a phone — the rule is
    /// about width, and that is the right answer for that width.
    @Test func iPadPortraitIsMediumBesideAnOrdinarySidebar() {
        #expect(besideSidebar(window: 744) == [.medium, .medium, .compact])
        #expect(besideSidebar(window: 1024) == [.medium, .medium, .medium])
    }

    /// The Mac at its 720-point minimum window: medium, unless the sidebar is dragged to 320.
    @Test func macAtMinimumWindowIsMediumBesideAnOrdinarySidebar() {
        #expect(besideSidebar(window: 720) == [.medium, .medium, .compact])
    }

    /// The Mac's default window gives Home 880 beside the ideal sidebar: wide, 20 points above the
    /// line. Dragging the sidebar to 320 takes Home to 780 and medium, which is correct.
    @Test func macDefaultIsWideTwentyAboveTheLine() {
        let window: CGFloat = 1100
        #expect(besideSidebar(window: window) == [.wide, .wide, .medium])
        #expect(window - 220 - AppBreakpoint.homeWide == 20)
    }

    /// iPad landscape, full screen. The iPad mini (1133) gives Home 913 beside the ideal sidebar,
    /// 53 above the line; at a 320 sidebar it is 813 and medium.
    @Test func iPadLandscapeIsWide() {
        #expect(besideSidebar(window: 1133) == [.wide, .wide, .medium])
        #expect(1133 - 220 - AppBreakpoint.homeWide == 53)
        #expect(besideSidebar(window: 1366) == [.wide, .wide, .wide])
    }

    // MARK: The margin that follows the class

    @Test func thePageMarginGrowsWithTheClassFromTheSpacingScale() {
        #expect(AppSpacing.homePageMargin(.compact) == AppSpacing.lg)
        #expect(AppSpacing.homePageMargin(.medium) == AppSpacing.xl)
        #expect(AppSpacing.homePageMargin(.wide) == AppSpacing.xxl)
    }

    // MARK: The rule that outranks the others

    @Test(arguments: [320.0, 480.0, 700.0, 860.0, 1400.0])
    func anAccessibilitySizeIsCompactAtEveryWidth(width: CGFloat) {
        #expect(homeClass(width, ax: true) == .compact)
    }
}
