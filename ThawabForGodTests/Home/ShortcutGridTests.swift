//
//  ShortcutGridTests.swift
//  ThawabForGodTests
//

import CoreGraphics // CGFloat; MEMBER_IMPORT_VISIBILITY means it is not re-exported
import Testing
@testable import ThawabForGod

/// The shortcut tiles' column rule (Addendum A, T17): columns by the grid's own width, at least
/// two, capped by class and by count; a lone last tile spanning its row (D10); a list at
/// accessibility sizes; and a tint that belongs to the shortcut rather than to its place.
struct ShortcutGridTests {

    private static let classes: [HomeWidthClass] = [.compact, .medium, .wide]

    /// The width the grid measures inside a page of `pageWidth`: the page less its margins, and
    /// at wide one of the two columns of a flow capped at `fourColumn`.
    private static func gridWidth(page pageWidth: CGFloat) -> CGFloat {
        let widthClass = AppBreakpoint.homeWidthClass(width: pageWidth, isAccessibilitySize: false)
        let margin = AppSpacing.homePageMargin(widthClass)
        let content = min(pageWidth - 2 * margin, AppBreakpoint.fourColumn)
        guard widthClass == .wide else { return content }
        return (content - HomeFlowPlan.cardGap(widthClass)) / 2
    }

    private func columns(page pageWidth: CGFloat, count: Int = 8) -> Int? {
        let widthClass = AppBreakpoint.homeWidthClass(width: pageWidth, isAccessibilitySize: false)
        guard case .grid(let columns) = ShortcutGrid.arrangement(
            count: count,
            availableWidth: Self.gridWidth(page: pageWidth),
            widthClass: widthClass,
            isAccessibilitySize: false
        ) else { return nil }
        return columns
    }

    // MARK: Columns by width

    @Test func aPhoneHasTwoColumns() {
        #expect(columns(page: 390) == 2)
    }

    @Test func theDuoCoverHasTwoColumns() {
        #expect(columns(page: 466) == 2)
    }

    @Test func mediumHasFourColumns() {
        #expect(columns(page: 700) == 4)
    }

    /// Wide is a half-width column: 1100 less 32 a side, less the gap, halved — three tiles.
    @Test func theWideHalfColumnHasThreeColumns() {
        #expect(columns(page: 1100) == 3)
    }

    /// The smallest compact width would fit one tile; the rule never goes below two.
    @Test func neverFewerThanTwoColumns() {
        #expect(columns(page: 320) == 2)
        #expect(ShortcutGrid.arrangement(
            count: 8, availableWidth: 0, widthClass: .compact, isAccessibilitySize: false
        ) == .grid(columns: 2))
    }

    @Test(arguments: classes)
    func theClassCapsTheColumns(widthClass: HomeWidthClass) {
        let arrangement = ShortcutGrid.arrangement(
            count: 8, availableWidth: 10_000, widthClass: widthClass, isAccessibilitySize: false
        )
        #expect(arrangement == .grid(columns: ShortcutGrid.maximumColumns(widthClass)))
        #expect(ShortcutGrid.maximumColumns(.compact) == 3)
        #expect(ShortcutGrid.maximumColumns(.medium) == 4)
        #expect(ShortcutGrid.maximumColumns(.wide) == 4)
    }

    /// A larger text size scales the minimum tile, so the same width fits fewer.
    @Test func aWiderMinimumTileFitsFewer() {
        let normal = ShortcutGrid.arrangement(count: 8, availableWidth: 652, widthClass: .medium, isAccessibilitySize: false)
        let scaled = ShortcutGrid.arrangement(
            count: 8, availableWidth: 652, minimumTileWidth: 200, widthClass: .medium, isAccessibilitySize: false
        )
        #expect(normal == .grid(columns: 4))
        #expect(scaled == .grid(columns: 3))
    }

    /// Never more columns than shortcuts, at every pinned width; and every shortcut is drawn.
    @Test(arguments: [CGFloat(320), 390, 466, 700, 1100], 1...8)
    func neverMoreColumnsThanShortcuts(page: CGFloat, count: Int) throws {
        let columns = try #require(columns(page: page, count: count))
        #expect(columns >= 1)
        #expect(columns <= count)

        let rows = ShortcutGrid.rowSizes(count: count, columns: columns)
        let drawn = rows.reduce(0) { total, row in
            switch row {
            case .tiles(let n): total + n
            case .spanning: total + 1
            }
        }
        #expect(drawn == count)
    }

    // MARK: D10

    /// Five on two columns are two, two and one — and the one spans its row rather than leaving a
    /// hole beside it.
    @Test func aLoneLastTileSpans() {
        #expect(ShortcutGrid.rowSizes(count: 5, columns: 2) == [.tiles(2), .tiles(2), .spanning])
        #expect(ShortcutGrid.rowSizes(count: 7, columns: 3) == [.tiles(3), .tiles(3), .spanning])
    }

    @Test func aFullOrLongerLastRowDoesNotSpan() {
        #expect(ShortcutGrid.rowSizes(count: 4, columns: 2) == [.tiles(2), .tiles(2)])
        #expect(ShortcutGrid.rowSizes(count: 7, columns: 4) == [.tiles(4), .tiles(3)])
    }

    /// One shortcut is one column, and a single tile on a one-column grid is not "spanning".
    @Test func oneShortcutIsOneTile() {
        #expect(ShortcutGrid.arrangement(count: 1, availableWidth: 358, widthClass: .compact, isAccessibilitySize: false)
            == .grid(columns: 1))
        #expect(ShortcutGrid.rowSizes(count: 1, columns: 1) == [.tiles(1)])
    }

    @Test func nothingToDrawIsNoRows() {
        #expect(ShortcutGrid.rowSizes(count: 0, columns: 2) == [])
    }

    // MARK: Accessibility sizes

    @Test(arguments: classes, [CGFloat(358), 652, 506])
    func anAccessibilitySizeIsAListAtEveryWidth(widthClass: HomeWidthClass, width: CGFloat) {
        for count in 1...HomeLayout.maximumVisibleShortcuts {
            #expect(
                ShortcutGrid.arrangement(
                    count: count, availableWidth: width, widthClass: widthClass, isAccessibilitySize: true
                ) == .list
            )
        }
    }

    // MARK: Tint

    /// `faint, soft, strong` by declaration order, so a tile's tint never depends on where it is.
    @Test func theTintCyclesInDeclarationOrder() {
        let steps: [AppGlassTint] = [.faint, .soft, .strong]
        for (index, shortcut) in HomeShortcut.allCases.enumerated() {
            #expect(shortcut.tint == steps[index % 3], "\(shortcut)")
        }
    }

    @Test func noShortcutIsUntinted() {
        #expect(HomeShortcut.allCases.allSatisfy { $0.tint != .none })
    }
}
