//
//  MushafMarkScopeTests.swift
//  ThawabForGodTests
//

import Testing
@testable import ThawabForGod

/// The selection and highlights narrowed to one page or line, so a tap changes the inputs of only
/// the lines it touches and the rest of the page is skipped.
struct MushafMarkScopeTests {

    private let first = VerseReference(surah: 2, verse: 1)
    private let second = VerseReference(surah: 2, verse: 2)
    private let elsewhere = VerseReference(surah: 3, verse: 7)

    /// Line 3: 2:1 only. Line 4: the end of 2:1 and the start of 2:2.
    private var page: MushafPage { MushafPageAccessibilityTests.handBuiltPage() }
    private var lineOne: MushafLine { page.lines[2] }
    private var lineTwo: MushafLine { page.lines[3] }

    @Test func selectionOnThePageIsKept() {
        #expect(page.selection(first) == first)
        #expect(page.selection(second) == second)
    }

    @Test func selectionOffThePageIsNil() {
        #expect(page.selection(elsewhere) == nil)
        #expect(page.selection(nil) == nil)
    }

    @Test func selectionReachesEveryLineItsAyahIsOn() {
        #expect(lineOne.selection(first) == first)
        #expect(lineTwo.selection(first) == first)
    }

    @Test func selectionOfAnotherAyahLeavesALineUnchanged() {
        // 2:2 starts on line 4 only: line 3 is handed nil, as it was before the tap.
        #expect(lineOne.selection(second) == nil)
        #expect(lineTwo.selection(second) == second)
        #expect(lineOne.selection(elsewhere) == nil)
    }

    @Test func headerAndBasmalaLinesNeverCarryASelection() {
        #expect(page.lines[0].selection(first) == nil)
        #expect(page.lines[1].selection(first) == nil)
    }

    @Test func highlightsAreNarrowedToTheLinesOwnAyahs() {
        let all: [VerseReference: HighlightColor] = [first: .yellow, second: .green, elsewhere: .blue]
        #expect(lineOne.highlights(in: all) == [first: .yellow])
        #expect(lineTwo.highlights(in: all) == [first: .yellow, second: .green])
        #expect(page.lines[0].highlights(in: all).isEmpty)
    }

    @Test func aHighlightElsewhereLeavesALinesShareUnchanged() {
        let before: [VerseReference: HighlightColor] = [first: .yellow]
        let after: [VerseReference: HighlightColor] = [first: .yellow, elsewhere: .blue]
        #expect(lineOne.highlights(in: before) == lineOne.highlights(in: after))
    }
}
