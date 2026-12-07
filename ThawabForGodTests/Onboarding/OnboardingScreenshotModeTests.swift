//
//  OnboardingScreenshotModeTests.swift
//  ThawabForGodTests
//

#if DEBUG
import Foundation
import Testing
@testable import ThawabForGod

/// The screenshot day, as the app's own calendar sees it. The plan asks for "about 17 Ramadan
/// 1447"; this pins what Umm al-Qura actually gives, with no day offset, so a change to the engine
/// or the date shows up here rather than as a wrong date in every screenshot.
struct OnboardingScreenshotModeTests {

    @Test func theScreenshotDayIsInTheMiddleOfRamadan1447() {
        let hijri = HijriDateService(dayOffset: { 0 }).hijriComponents(for: OnboardingScreenshotMode.instant)
        #expect(hijri.month == .ramadan)
        #expect(hijri.year == 1447)
        #expect(hijri.day == 17)
    }

    @Test func theScreenshotDayIsAFriday() {
        let weekday = Calendar(identifier: .gregorian).component(.weekday, from: OnboardingScreenshotMode.instant)
        #expect(weekday == 6)
    }

    @Test func theClockIsStopped() {
        let clock = ScreenshotClock()
        #expect(clock.now == OnboardingScreenshotMode.instant)
    }

    @Test func theScreenshotOptionsAreParsed() {
        let options = OnboardingLaunchOptions(arguments: [
            "Noor", "-screenshotMode", "YES", "-appearance", "dark",
            "-onboardingOpen", "noor://hadith", "-onboardingSettingsRoute", "prayerTimes",
        ])
        #expect(options.screenshotMode)
        #expect(options.appearance == .dark)
        #expect(options.openLink == .hadith)
        #expect(options.settingsRoute == .prayerTimes)
    }
}
#endif
