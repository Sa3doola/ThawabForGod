//
//  ShortcutGridTests.swift
//  ThawabForGodTests
//

import Testing
@testable import ThawabForGod

/// The shortcut circles' column rule (redesign P8): one row while it fits, balanced rows past
/// that, never a single circle on a row of its own, and a list at accessibility sizes.
struct ShortcutGridTests {

    private static let classes: [HomeWidthClass] = [.compact, .medium, .wide]

    private func columns(_ count: Int, _ widthClass: HomeWidthClass) -> Int? {
        guard case .grid(let columns) = ShortcutGrid.arrangement(
            count: count, widthClass: widthClass, isAccessibilitySize: false
        ) else { return nil }
        return columns
    }

    @Test(arguments: classes, 1...6)
    func noRowIsASingleOrphan(widthClass: HomeWidthClass, count: Int) throws {
        let columns = try #require(columns(count, widthClass))
        let rows = ShortcutGrid.rowSizes(count: count, columns: columns)

        #expect(rows.reduce(0, +) == count)
        #expect(columns <= ShortcutGrid.maximumColumns(widthClass))
        if count > 1 {
            #expect(rows.allSatisfy { $0 > 1 }, "\(count) on \(widthClass) left \(rows)")
        }
    }

    @Test func compactPutsUpToFiveOnOneRowAndSixAsThreeAndThree() {
        #expect((1...5).map { columns($0, .compact) } == [1, 2, 3, 4, 5])
        #expect(columns(6, .compact) == 3)
    }

    @Test func mediumPutsUpToSixOnOneRow() {
        #expect((1...6).map { columns($0, .medium) } == [1, 2, 3, 4, 5, 6])
    }

    /// Wide is a half-width card, so it is a phone again.
    @Test func wideMatchesCompact() {
        #expect((1...6).map { columns($0, .wide) } == (1...6).map { columns($0, .compact) })
    }

    /// Past six the rule still balances: seven on a phone are four and three, eight four and four.
    @Test func upToTheCeilingTheRowsStayBalanced() throws {
        for count in 7...HomeLayout.maximumVisibleShortcuts {
            for widthClass in Self.classes {
                let columns = try #require(columns(count, widthClass))
                let rows = ShortcutGrid.rowSizes(count: count, columns: columns)
                #expect(rows.max()! - rows.min()! <= 1, "\(count) on \(widthClass) left \(rows)")
            }
        }
    }

    @Test(arguments: classes)
    func anAccessibilitySizeIsAListAtEveryWidth(widthClass: HomeWidthClass) {
        for count in 1...6 {
            #expect(
                ShortcutGrid.arrangement(count: count, widthClass: widthClass, isAccessibilitySize: true) == .list
            )
        }
    }

    @Test func rowSizesFillLeadingRowsFirst() {
        #expect(ShortcutGrid.rowSizes(count: 7, columns: 4) == [4, 3])
        #expect(ShortcutGrid.rowSizes(count: 0, columns: 4) == [])
    }
}
