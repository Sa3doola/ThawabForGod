//
//  HomeUITestSupport.swift
//  ThawabForGodUITests
//

import XCTest

/// Launching Home in a known state, and reading its sections back out of the accessibility tree.
///
/// Every Home UI test runs in `-screenshotMode` (DEBUG), as `PrayerTimesSmokeTests` does: an
/// in-memory settings store and SwiftData, Makkah, Umm al-Qura, a reading position at 3:1, two
/// recent activities, and a clock stopped at 09:41 on 6 March 2026. Nothing touches the
/// simulator's real install, and because the clock does not move, a label read twice is the same
/// label unless the screen itself changed it.
enum HomeUITest {
    /// Home's sections in the order a reader who never customized sees them: the declaration order
    /// of `HomeSectionKind`, less the reserved cases, with the calendar above Recent activity
    /// (redesign D3). Screenshot mode seeds a reading position and two activities, so both
    /// conditional sections are drawn.
    ///
    /// Each is an accessibility container carrying `home.section.<raw value>`; see `HomeView`.
    static let sectionOrder = [
        "nextPrayer",
        "shortcuts",
        "continueReading",
        "islamicCalendar",
        "lastActivity",
    ]

    /// The three titles Home can have; which one depends on the hour.
    static let greetings = ["Good morning", "Good afternoon", "Good evening"]

    /// Launches the app on Home, upright or on its side, and waits for the prayer card.
    @MainActor
    static func launch(
        landscape: Bool = false,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIApplication {
        // Before the launch, so the first layout is already the one the test wants.
        rotate(landscape: landscape)

        let app = XCUIApplication()
        app.launchArguments = [
            "-screenshotMode", "YES",
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-ApplePersistenceIgnoreState", "YES",
        ]
        // The screenshot day is 09:41 *local*; Makkah's zone keeps it 09:41 in Makkah.
        app.launchEnvironment["TZ"] = "Asia/Riyadh"
        app.launch()

        XCTAssertTrue(
            app.buttons["home.nextPrayer"].waitForExistence(timeout: 15),
            "Home's prayer card is not on screen",
            file: file, line: line
        )
        // The seed is recorded after launch, one activity at a time and the Quran's first. While
        // only the Quran's is in, Recent activity has nothing to draw beside Continue reading and
        // is absent, so a test reading the page that early sees four sections, not five. Every
        // test here starts from the page as `sectionOrder` describes it.
        XCTAssertTrue(
            app.homeSection("lastActivity").waitForExistence(timeout: 15),
            "Recent activity never appeared: the screenshot seed did not reach Home",
            file: file, line: line
        )
        return app
    }

    /// Turns the device; a no-op on the Mac, which has no orientation.
    @MainActor
    static func rotate(landscape: Bool) {
        #if os(iOS)
        XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
        #endif
    }

    /// Lets a layout pass and any scroll momentum finish. The UI is not asked anything meanwhile.
    static func settle(_ seconds: TimeInterval = 1) {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
    }
}

extension XCUIApplication {
    /// Home's navigation bar: the one carrying the Customize button. On an iPad the sidebar has a
    /// bar of its own, so "the first navigation bar" is not necessarily Home's.
    var homeNavigationBar: XCUIElement {
        navigationBars.containing(.button, identifier: "home.customize").firstMatch
    }

    /// Home's vertical scroll view. Recent activity's sideways scroller is a scroll view too, so
    /// this is the one holding the prayer card.
    var homeScrollView: XCUIElement {
        scrollViews.containing(.button, identifier: "home.nextPrayer").firstMatch
    }

    /// One of Home's sections, by its `HomeSectionKind` raw value.
    func homeSection(_ kind: String) -> XCUIElement {
        descendants(matching: .any)["home.section.\(kind)"]
    }

    /// Home's sections in accessibility order: the order VoiceOver moves through them, which is a
    /// depth-first walk of the tree as the app publishes it — not the order they are drawn in.
    func homeSectionsInAccessibilityOrder() throws -> [String] {
        let prefix = "home.section."
        var order: [String] = []

        func walk(_ element: XCUIElementSnapshot) {
            if element.identifier.hasPrefix(prefix) {
                order.append(String(element.identifier.dropFirst(prefix.count)))
            }
            element.children.forEach(walk)
        }
        try walk(homeScrollView.snapshot())
        return order
    }

    /// The part of the window Home's content can be seen in: below its navigation bar and inside
    /// its scroll view. A large title collapses as the page scrolls, so this is read fresh.
    var homeViewport: CGRect {
        let scroll = homeScrollView.frame
        let top = max(scroll.minY, homeNavigationBar.frame.maxY)
        return CGRect(x: scroll.minX, y: top, width: scroll.width, height: max(0, scroll.maxY - top))
    }

    /// The first section, in the reader's order, with any part of it inside the viewport — what
    /// the reader is looking at the top of. `nil` if none is.
    func firstVisibleHomeSection() -> String? {
        let viewport = homeViewport
        return HomeUITest.sectionOrder.first { kind in
            let frame = homeSection(kind).frame
            return frame.maxY > viewport.minY + 1 && frame.minY < viewport.maxY - 1
        }
    }

    /// Whether a section is at least partly inside the viewport.
    func isHomeSectionOnScreen(_ kind: String) -> Bool {
        homeSection(kind).frame.intersects(homeViewport.insetBy(dx: 0, dy: 1))
    }
}
