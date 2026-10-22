//
//  OnboardingFlowUITests.swift
//  ThawabForGodUITests
//

import XCTest

/// The paged first run, end to end: a fresh run reaches Home by skipping, and by walking every
/// page. `-onboardingReset YES` (DEBUG) makes each launch a first run, since a UI test cannot
/// reinstall the app between cases. No permission is granted, which is the point — none is
/// load-bearing.
final class OnboardingFlowUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-onboardingReset", "YES", "-AppleLanguages", "(en)"]
        app.launch()
    }

    private var primary: XCUIElement { app.buttons["onboarding.primary"] }

    /// Home is on screen: the tab bar on a compact width, the sidebar otherwise.
    private func assertHomeAppears(file: StaticString = #filePath, line: UInt = #line) {
        let tabBar = app.tabBars.firstMatch
        let sidebar = app.descendants(matching: .any)["app.sidebar.home"]
        let appeared = tabBar.waitForExistence(timeout: 10) || sidebar.waitForExistence(timeout: 2)
        XCTAssertTrue(appeared, "Home did not appear after onboarding", file: file, line: line)
    }

    func testSkippingReachesHome() {
        XCTAssertTrue(primary.waitForExistence(timeout: 10))
        let skip = app.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        skip.tap()

        assertHomeAppears()
    }

    func testWalkingEveryPageReachesHome() {
        XCTAssertTrue(primary.waitForExistence(timeout: 10))
        // The catalog has about fifteen pages; the bound only stops a broken flow looping forever.
        for _ in 0..<30 {
            guard primary.exists else { break }
            primary.tap()
        }

        assertHomeAppears()
    }
}
