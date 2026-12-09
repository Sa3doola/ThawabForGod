//
//  HomeLayoutTests.swift
//  ThawabForGodUITests
//

import XCTest

/// T13: Home's arrangement as VoiceOver and a rotating iPad see it.
///
/// **VoiceOver order is the reader's order at every width** (redesign §3.2). At compact the page
/// is one column, so the two agree by construction. At wide the sections are dealt into two
/// columns by index, and the drawn order is no longer the reading order: Recent activity sits in
/// the right column *above* the calendar in the left one. Left to itself SwiftUI orders the
/// accessibility tree by position and reads Recent activity first, so `HomeView` makes each
/// section a container and ranks them by their place in the arrangement. The wide case is the
/// one that can fail.
///
/// **The reader's place survives a rotation** (§3.7 rules 4 and 5). On an iPad, portrait is
/// medium and landscape is wide.
@MainActor
final class HomeLayoutTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        addTeardownBlock { @MainActor in
            HomeUITest.rotate(landscape: false)
        }
    }

    // MARK: - VoiceOver order

    /// Compact: an iPhone upright.
    func testVoiceOverOrderIsTheSectionOrderAtCompact() throws {
        try XCTSkipUnless(TestPlatform.isPhone, "compact is an iPhone upright")

        let app = HomeUITest.launch()
        XCTAssertEqual(try app.homeSectionsInAccessibilityOrder(), HomeUITest.sectionOrder)
    }

    /// Wide: an iPad on its side, where the sections are two columns.
    func testVoiceOverOrderIsTheSectionOrderAtWide() throws {
        try XCTSkipUnless(TestPlatform.isPad, "wide is an iPad in landscape")

        let app = HomeUITest.launch(landscape: true)
        assertTwoColumns(app)
        XCTAssertEqual(try app.homeSectionsInAccessibilityOrder(), HomeUITest.sectionOrder)
    }

    // MARK: - Recent activity beside Continue reading

    /// Screenshot mode has a reading position and two activities, the Quran's and the adhkar's.
    /// Continue reading already says where the reader is in the Quran, so Recent activity carries
    /// the adhkar alone (redesign P7, REVIEW-R2 finding 1) — at whatever width this device draws.
    func testRecentActivityLeavesOutTheQuranBesideContinueReading() throws {
        let app = HomeUITest.launch()
        XCTAssertTrue(app.buttons["home.continueReading"].waitForExistence(timeout: 10), "Continue reading is not on Home")

        let recent = app.homeSection("lastActivity")
        let adhkar = recent.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Adhkar")).firstMatch
        XCTAssertTrue(adhkar.waitForExistence(timeout: 10), "Recent activity has no adhkar chip")

        let quran = recent.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Quran"))
        XCTAssertEqual(quran.count, 0, "Recent activity repeats the Quran beside Continue reading")
    }

    // MARK: - Recent activity, read once

    /// A Recent activity card is one button whose label is the kind and the place and whose value
    /// is the count (REVIEW-A finding 2). Screenshot mode's adhkar activity is 8 of 24.
    ///
    /// Only what XCUITest can certify: it lists a combined element's children whether or not
    /// VoiceOver can reach them, so that half is `RecentActivityVoiceOverTests`, which reads the
    /// UIAccessibility tree VoiceOver walks.
    func testRecentActivityCardCarriesTheCountAsItsValue() throws {
        let app = HomeUITest.launch()
        let recent = app.homeSection("lastActivity")
        let adhkar = recent.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Adhkar")).firstMatch
        XCTAssertTrue(adhkar.waitForExistence(timeout: 10), "Recent activity has no adhkar chip")

        let isolates = CharacterSet(charactersIn: "\u{2066}\u{2067}\u{2068}\u{2069}")
        let value = (adhkar.value as? String ?? "").unicodeScalars.filter { !isolates.contains($0) }
        XCTAssertEqual(String(String.UnicodeScalarView(value)), "8 of 24", "the card's value is not the count")
        XCTAssertFalse(adhkar.label.contains("24"), "the count is in the label as well as the value: \(adhkar.label)")
    }

    // MARK: - Rotation

    /// Rotating medium ↔ wide keeps the reader's place and does not restart the countdown.
    ///
    /// **Why not literally "Recent activity at the top".** The plan's scenario scrolls Recent
    /// activity to the top of the screen first. On an iPad that cannot be done: Home is little more
    /// than one screen tall there (portrait does not scroll at all), and Recent activity is the
    /// last section, so the page ends long before it could reach the top. The test does the
    /// nearest thing that can: it scrolls as far towards Recent activity as Home goes, in
    /// landscape where the page scrolls, and then asserts what the plan's scenario was for —
    /// after each turn, the first section in view is the one that was, and Recent activity, which
    /// the reader scrolled down to, has not left the screen. On a device where it can reach the
    /// top, the first assertion is the plan's exactly.
    ///
    /// **The countdown.** The screenshot clock is stopped, so the countdown cannot be watched
    /// counting; what can be asserted is that a rotation does not put the card back to its
    /// loading state or to a different figure. That the ticking loop is not restarted at all is
    /// T5's unit test (a spy counting `start()`).
    func testRotationKeepsTheReadersPlaceAndTheCountdown() throws {
        try XCTSkipUnless(TestPlatform.isPad, "medium ↔ wide by rotation is an iPad")

        let app = HomeUITest.launch(landscape: true)
        assertTwoColumns(app)

        let countdown = app.staticTexts["home.nextPrayer.countdown"]
        XCTAssertTrue(countdown.waitForExistence(timeout: 5), "The hero has no countdown")
        let figure = countdown.label
        XCTAssertFalse(figure.isEmpty)

        scrollTowardsTheTop(of: "lastActivity", in: app)
        XCTAssertTrue(app.isHomeSectionOnScreen("lastActivity"), "Recent activity did not come into view")
        let place = try XCTUnwrap(app.firstVisibleHomeSection(), "No section is in view")

        for landscape in [false, true] {
            let turn = landscape ? "back to landscape" : "to portrait"
            HomeUITest.rotate(landscape: landscape)
            waitForOrientation(landscape: landscape, in: app)

            XCTAssertEqual(app.firstVisibleHomeSection(), place, "The first section in view changed on turning \(turn)")
            XCTAssertTrue(app.isHomeSectionOnScreen("lastActivity"), "Recent activity left the screen on turning \(turn)")
            XCTAssertTrue(countdown.exists, "The countdown is gone after turning \(turn)")
            XCTAssertEqual(countdown.label, figure, "The countdown changed on turning \(turn)")
        }
    }

    // MARK: - Helpers

    /// Wide deals the sections into two columns: Shortcuts and Continue reading share a row.
    private func assertTwoColumns(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let shortcuts = app.homeSection("shortcuts").frame
        let reading = app.homeSection("continueReading").frame
        XCTAssertEqual(shortcuts.minY, reading.minY, accuracy: 1, "Home is not two columns", file: file, line: line)
        XCTAssertNotEqual(shortcuts.minX, reading.minX, accuracy: 1, "Home is not two columns", file: file, line: line)
    }

    /// Swipes up until `kind` is at the top of the viewport or the page will not go further.
    private func scrollTowardsTheTop(of kind: String, in app: XCUIApplication) {
        let section = app.homeSection(kind)
        var previous = CGFloat.infinity
        for _ in 0..<8 {
            let top = section.frame.minY
            guard top > app.homeViewport.minY + 1, top < previous - 1 else { break }
            previous = top
            #if os(iOS)
            app.homeScrollView.swipeUp(velocity: .slow)
            #endif
            HomeUITest.settle()
        }
    }

    /// Waits for the window to take the new shape and the layout to follow it.
    private func waitForOrientation(landscape: Bool, in app: XCUIApplication) {
        let window = app.windows.firstMatch
        let turned = NSPredicate { _, _ in
            let frame = window.frame
            return landscape ? frame.width > frame.height : frame.height > frame.width
        }
        let expectation = XCTNSPredicateExpectation(predicate: turned, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 10), .completed, "The device did not turn")
        HomeUITest.settle(1.5)
    }
}
