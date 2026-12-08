import XCTest

@MainActor
final class PrayerMonthChevronTests: XCTestCase {
    func testEachChevronChangesOnlyOneMonthOnIPhone() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-screenshotMode", "YES",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-ApplePersistenceIgnoreState", "YES",
            "-onboardingOpen", "noor://prayer-times"
        ]
        app.launchEnvironment["TZ"] = "Asia/Riyadh"
        app.launch()

        let calendar = app.buttons["Prayer Calendar"]
        XCTAssertTrue(calendar.waitForExistence(timeout: 15))
        calendar.tap()

        let heading = app.staticTexts["prayerMonth.heading"]
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
        let initial = heading.label

        let next = app.buttons["Next Month"]
        XCTAssertTrue(next.exists)
        next.tap()
        XCTAssertNotEqual(heading.label, initial)

        let previous = app.buttons["Previous Month"]
        XCTAssertTrue(previous.exists)
        previous.tap()
        XCTAssertEqual(heading.label, initial)
    }
}
