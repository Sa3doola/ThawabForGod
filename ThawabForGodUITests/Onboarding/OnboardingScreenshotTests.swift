//
//  OnboardingScreenshotTests.swift
//  ThawabForGodUITests
//
//  O5.2: the screens onboarding's catalog shows, captured in `-screenshotMode` (a fixed day, place
//  and data). Driven by `Tools/OnboardingShots/run.sh`, which sets the language and appearance per
//  run; with TEST_RUNNER_ONBOARDING_SCREENSHOT_DIR set, each lands at
//  <dir>/<device>/<lang>/<appearance>/<name>.png — the layout `import_assets.py` reads.
//
//  For eyes, not assertions: each test only checks that its screen arrived before capturing.
//

import XCTest

@MainActor
final class OnboardingScreenshotTests: XCTestCase {

    private static let environment = ProcessInfo.processInfo.environment
    /// `ar` or `en`, from run.sh. English when run by hand.
    private static let language = environment["ONBOARDING_LANG"] ?? "en"
    /// `light` or `dark`, from run.sh.
    private static let appearance = environment["ONBOARDING_APPEARANCE"] ?? "light"

    override func setUp() async throws {
        continueAfterFailure = false
    }

    // MARK: Screens

    func testHome() throws {
        let app = launch()
        XCTAssertTrue(homeAppeared(app))
        capture(app, "home")
    }

    func testPrayerTimes() throws {
        let app = launch(["-onboardingOpen", "noor://prayer-times"])
        XCTAssertTrue(app.sheets.firstMatch.waitForExistence(timeout: 10) || homeAppeared(app))
        capture(app, "prayerTimes")
    }

    func testRemindersSettings() throws {
        try XCTSkipIf(TestPlatform.isMac, "The Mac reaches Settings through its own scene (⌘,); captured by hand.")
        let app = launch(["-onboardingSettingsRoute", "prayerTimes"])
        let title = Self.language == "ar" ? "إعدادات الصلاة" : "Prayer Settings"
        let openSettings = app.buttons[title]
        XCTAssertTrue(openSettings.waitForExistence(timeout: 10))
        openSettings.tap()
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 10))
        capture(app, "remindersSettings")
    }

    func testMushaf() throws {
        let app = launch(["-quranMode", "mushaf", "-quranPage", "50"])
        waitForReader(app)
        XCTAssertTrue(app.ayahElements.firstMatch.waitForExistence(timeout: 20))
        capture(app, "mushaf")
    }

    func testQuranSeparatedWithTafsir() throws {
        let app = launch(["-quranMode", "separated", "-quranSurah", "2", "-quranAyah", "255", "-quranPanel", "2:255"])
        waitForReader(app)
        XCTAssertTrue(app.ayahElement(verse: 255).waitForExistence(timeout: 20))
        capture(app, "quranSeparated")
    }

    func testHadith() throws {
        let app = launch(["-onboardingOpen", "noor://hadith"])
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        capture(app, "hadith")
    }

    func testCalendarMoon() throws {
        let app = launch(["-onboardingOpen", "noor://calendar"])
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        capture(app, "calendarMoon")
    }

    func testAdhkar() throws {
        let app = launch(["-onboardingOpen", "noor://adhkar"])
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        capture(app, "adhkar")
    }

    /// The Mac's status item, for the login-item page: the whole screen, because the menu bar is
    /// not part of the app's window.
    func testMenuBar() throws {
        try XCTSkipUnless(TestPlatform.isMac, "Mac only")
        let app = launch()
        XCTAssertTrue(homeAppeared(app))
        waitForStillScreen(app)
        save(XCUIScreen.main.screenshot(), name: "menuBar")
    }

    // MARK: Support

    private func launch(_ options: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-screenshotMode", "YES",
            "-appearance", Self.appearance,
            "-AppleLanguages", "(\(Self.language))",
            "-AppleLocale", Self.language == "ar" ? "ar_SA" : "en_US",
            "-ApplePersistenceIgnoreState", "YES",
        ] + options
        // The screenshot place is Makkah; its times read right only on Makkah's clock.
        app.launchEnvironment["TZ"] = "Asia/Riyadh"
        app.launch()
        return app
    }

    private func homeAppeared(_ app: XCUIApplication) -> Bool {
        app.tabBars.firstMatch.waitForExistence(timeout: 10)
            || app.descendants(matching: .any)["app.sidebar.home"].waitForExistence(timeout: 2)
    }

    /// Waits until two screenshots in a row are identical, so a capture never lands mid-animation —
    /// polling the screen rather than sleeping a guessed interval. Gives up after a few seconds
    /// (the moon scene may never fully settle) and captures what is there.
    private func waitForStillScreen(_ app: XCUIApplication) {
        var previous = Data()
        for _ in 0..<20 {
            let current = (TestPlatform.isMac ? app.windows.firstMatch.screenshot() : app.screenshot()).pngRepresentation
            if current == previous { return }
            previous = current
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        waitForStillScreen(app)
        let screenshot = TestPlatform.isMac ? app.windows.firstMatch.screenshot() : app.screenshot()
        save(screenshot, name: name)
    }

    private func save(_ screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(TestPlatform.deviceName)-\(Self.language)-\(Self.appearance)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let directory = Self.environment["ONBOARDING_SCREENSHOT_DIR"], !directory.isEmpty else { return }
        let device = TestPlatform.isMac ? "mac" : (TestPlatform.isPad ? "pad" : "phone")
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
            .appendingPathComponent(device)
            .appendingPathComponent(Self.language)
            .appendingPathComponent(Self.appearance)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? screenshot.pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }
}
