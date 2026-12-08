//
//  HomeNavigationTests.swift
//  ThawabForGodUITests
//

import XCTest

/// T13: where Home's taps go, and what a pushed screen offers to come back with.
///
/// **The back button is never the greeting** (redesign §3.6, T7). Home's title is "Good morning",
/// and a pushed screen's back button would read it by default — a button labelled with a
/// salutation is not a way back anywhere. `HomeCoordinatorView` gives every destination the
/// editor toolbar role, so the button is drawn as a bare chevron. Asserted on the four screens T7
/// names: Today, the Qibla, Customize and the calendar. Its *accessibility label* is still the
/// greeting — see `assertBackLeadsHome`.
@MainActor
final class HomeNavigationTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = HomeUITest.launch()
    }

    /// Home → hero → Today → back to Home.
    func testTheHeroOpensTodayAndBackIsNotTheGreeting() throws {
        let greeting = try homeTitle()

        app.buttons["home.nextPrayer"].tap()
        assertBackLeadsHome(from: "Today's Prayer Times", greeting: greeting)
    }

    /// The toolbar's Customize button pushes the arranging screen onto Home's stack.
    func testCustomizeOpensFromTheToolbar() throws {
        let greeting = try homeTitle()

        let customize = app.homeNavigationBar.buttons["home.customize"]
        XCTAssertTrue(customize.waitForExistence(timeout: 5), "Home has no Customize button")
        XCTAssertEqual(customize.label, "Customize home")
        customize.tap()

        assertBackLeadsHome(from: "Customize home", greeting: greeting)
    }

    /// A shortcut circle opens its screen: the Qibla, on Home's own stack.
    func testAShortcutOpensItsScreen() throws {
        let greeting = try homeTitle()

        let qibla = app.homeSection("shortcuts").buttons["Qibla"]
        XCTAssertTrue(qibla.waitForExistence(timeout: 5), "The Qibla shortcut is not in the Shortcuts section")
        qibla.tap()

        assertBackLeadsHome(from: "Qibla", greeting: greeting)
    }

    /// The calendar card opens the Islamic calendar.
    func testTheCalendarCardOpensTheCalendar() throws {
        let greeting = try homeTitle()

        let card = app.buttons["home.islamicCalendar"]
        XCTAssertTrue(card.waitForExistence(timeout: 5), "The calendar card is not on Home")
        card.tap()

        assertBackLeadsHome(from: "Islamic Calendar", greeting: greeting)
    }

    // MARK: - Helpers

    /// Home's navigation title, which is the greeting (T7).
    private func homeTitle(file: StaticString = #filePath, line: UInt = #line) throws -> String {
        let bar = app.homeNavigationBar
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "Home has no navigation bar", file: file, line: line)
        let title = bar.identifier
        XCTAssertTrue(
            HomeUITest.greetings.contains(title),
            "Home's title is \"\(title)\", not a greeting", file: file, line: line
        )
        return title
    }

    /// On the screen titled `title`: the back button is a chevron or "Home", never the greeting,
    /// and it returns to Home.
    private func assertBackLeadsHome(
        from title: String,
        greeting: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let bar = app.navigationBars[title]
        XCTAssertTrue(bar.waitForExistence(timeout: 10), "\(title) did not open", file: file, line: line)

        // iOS 26 and later name it; iOS 18 does not, and there it is the bar's first button.
        let named = bar.buttons["BackButton"]
        let back = named.waitForExistence(timeout: 2) ? named : bar.buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: 5), "\(title) has no back button", file: file, line: line)

        // What is drawn: a bare chevron. A back button carrying a title — "Good morning" — is
        // several times this wide; the chevron alone is a 44-point target.
        XCTAssertLessThan(
            back.frame.width, 64,
            "\(title)'s back button is \(back.frame.width) points wide, so it carries a title", file: file, line: line
        )

        // What VoiceOver hears. UIKit keeps the previous screen's title as a minimal back
        // button's accessibility label, so the chevron is announced as the greeting (seen on
        // iPad iOS 18.6 and iPhone iOS 27). Recorded in PLAN.md under T13 as open; not strict, so
        // this does not start failing the day it is fixed.
        XCTExpectFailure("VoiceOver reads the chevron as Home's greeting (PLAN.md, T13 findings)", strict: false) {
            XCTAssertFalse(
                back.label.contains(greeting),
                "\(title)'s back button is announced as the greeting: \"\(back.label)\"", file: file, line: line
            )
        }

        back.tap()
        XCTAssertTrue(
            app.homeNavigationBar.buttons["home.customize"].waitForExistence(timeout: 10),
            "Back from \(title) did not return to Home", file: file, line: line
        )
        XCTAssertTrue(app.buttons["home.nextPrayer"].exists, file: file, line: line)
    }
}
