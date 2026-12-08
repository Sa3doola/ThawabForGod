//
//  PrayerTimesSmokeTests.swift
//  ThawabForGodUITests
//

import XCTest

/// T14: the prayer-times flow end to end on iOS, once.
///
/// Runs in `-screenshotMode` (DEBUG): an in-memory settings store, Makkah, Umm al-Qura and a clock
/// stopped at 09:41 on 6 March 2026, so the next prayer is Dhuhr and nothing on screen moves
/// between reads. Nothing here touches the simulator's real install.
///
/// State and widget assertions are the unit suite's (T4, T5); this only proves the screens are
/// wired to each other.
@MainActor
final class PrayerTimesSmokeTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = [
            "-screenshotMode", "YES",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        // The screenshot day is 09:41 *local*; Makkah's zone keeps it 09:41 in Makkah.
        app.launchEnvironment["TZ"] = "Asia/Riyadh"
        app.launch()
    }

    /// Home → Today → Settings → another method → Done → Home shows a different time.
    ///
    /// The Moonsighting Committee method adds five minutes to Dhuhr where Umm al-Qura adds none,
    /// so the next-prayer time cannot round to the same minute.
    func testChangingTheMethodChangesHomesTime() {
        let time = app.staticTexts["home.nextPrayer.time"]
        XCTAssertTrue(time.waitForExistence(timeout: 15), "Home's next-prayer time is not on screen")
        let before = time.label

        openToday()

        let settings = app.navigationBars.buttons["Prayer Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()

        // A menu picker's button reads "Calculation method, <current method>".
        let method = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Calculation method"))
            .firstMatch
        XCTAssertTrue(method.waitForExistence(timeout: 5), "The method picker is not in the sheet")
        method.tap()
        let moonsighting = app.buttons["Moonsighting Committee Worldwide"]
        XCTAssertTrue(moonsighting.waitForExistence(timeout: 5))
        moonsighting.tap()

        let done = app.navigationBars["Prayer Settings"].buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 10), "The settings sheet did not close")

        // Back from Today to Home.
        let todayBar = app.navigationBars["Today's Prayer Times"]
        XCTAssertTrue(todayBar.waitForExistence(timeout: 5))
        todayBar.buttons.element(boundBy: 0).tap()

        XCTAssertTrue(time.waitForExistence(timeout: 10))
        let changed = NSPredicate(format: "label != %@", before)
        let expectation = XCTNSPredicateExpectation(predicate: changed, object: time)
        XCTAssertEqual(
            XCTWaiter().wait(for: [expectation], timeout: 10), .completed,
            "Home's time is still \(before) after changing the method"
        )
    }

    /// Today → Calendar → next, then previous (the title changes each time) → Hijri ⇄ Gregorian.
    func testTheMonthPagesAndSwitchesCalendar() {
        openToday()

        let calendar = app.navigationBars.buttons["Prayer Calendar"]
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
        calendar.tap()

        let heading = app.staticTexts["prayerMonth.heading"]
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
        let initial = heading.label

        let next = app.buttons["Next Month"]
        XCTAssertTrue(next.exists)
        next.tap()
        let afterNext = heading.label
        XCTAssertNotEqual(afterNext, initial, "Next did not change the month")

        let previous = app.buttons["Previous Month"]
        XCTAssertTrue(previous.exists)
        previous.tap()
        XCTAssertNotEqual(heading.label, afterNext, "Previous did not change the month")
        XCTAssertEqual(heading.label, initial, "Next then previous did not return to the first month")

        // The month opens in the Hijri calendar, so the toggle offers the Gregorian one.
        let toGregorian = app.buttons["Gregorian"]
        revealAtTopOfList(toGregorian)
        toGregorian.tap()
        let gregorian = heading.label
        XCTAssertNotEqual(gregorian, initial, "The toggle did not change the month's calendar")

        let toHijri = app.buttons["Hijri"]
        revealAtTopOfList(toHijri)
        toHijri.tap()
        XCTAssertNotEqual(heading.label, gregorian, "The toggle did not switch back")
        XCTAssertEqual(heading.label, initial, "Switching back did not return to the same Hijri month")
    }

    /// The toggle is the list's first row, and the list scrolls itself to today whenever the
    /// month's calendar changes, so on a phone that row is usually scrolled away — and, the list
    /// being lazy, not even loaded.
    private func revealAtTopOfList(
        _ element: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let list = app.collectionViews.firstMatch
        for _ in 0..<10 where !(element.exists && element.isHittable) {
            list.swipeDown()
        }
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(element) is not in the month list",
                      file: file, line: line)
    }

    /// Taps Home's prayer card and waits for Today.
    private func openToday() {
        let card = app.buttons["home.nextPrayer"]
        XCTAssertTrue(card.waitForExistence(timeout: 15), "Home's prayer card is not on screen")
        card.tap()
        XCTAssertTrue(
            app.navigationBars["Today's Prayer Times"].waitForExistence(timeout: 10),
            "The card did not open Today"
        )
    }
}
