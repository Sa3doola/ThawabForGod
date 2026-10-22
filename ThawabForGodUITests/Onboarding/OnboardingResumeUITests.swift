//
//  OnboardingResumeUITests.swift
//  ThawabForGodUITests
//

import XCTest

/// Plan D4: picking the other language sends the reader to Settings, which may relaunch the app —
/// and the run must pick up on the language step rather than start again.
///
/// The test stops short of changing the system language (it cannot reach the Settings app's
/// picker reliably); it leaves through *Open Settings*, terminates the app as a language change
/// would, and relaunches it.
final class OnboardingResumeUITests: XCTestCase {

    func testLeavingForSettingsResumesOnTheLanguageStep() {
        let app = XCUIApplication()
        app.launchArguments = ["-onboardingReset", "YES", "-onboardingPage", "language", "-AppleLanguages", "(en)"]
        app.launch()

        let arabic = app.descendants(matching: .any)["onboarding.language.ar"]
        XCTAssertTrue(arabic.waitForExistence(timeout: 10))
        arabic.tap()

        let openSettings = app.buttons["onboarding.language.openSettings"]
        XCTAssertTrue(openSettings.waitForExistence(timeout: 5))
        openSettings.tap()

        // The system language changing relaunches the process; this is the same thing, minus
        // the change.
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        app.launch()

        XCTAssertTrue(
            app.descendants(matching: .any)["onboarding.language.ar"].waitForExistence(timeout: 10),
            "The run did not resume on the language step"
        )
    }
}
