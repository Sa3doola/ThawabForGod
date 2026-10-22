//
//  OnboardingLaunchOptionsTests.swift
//  ThawabForGodTests
//

#if DEBUG
import Foundation
import Testing
@testable import ThawabForGod

struct OnboardingLaunchOptionsTests {

    @Test func noArgumentsMeansNoEditor() {
        let options = OnboardingLaunchOptions(arguments: ["Noor"])
        #expect(options.focusEditorScreenshot == nil)
        #expect(options.device == nil)
    }

    @Test(arguments: [
        ("home", "Onboarding/home"),
        ("Preview/phone-home", "Onboarding/Preview/phone-home"),
        ("Onboarding/Preview/pad-home", "Onboarding/Preview/pad-home"),
    ])
    func theScreenshotIsLookedForUnderOnboarding(argument: String, expected: String) {
        let options = OnboardingLaunchOptions(arguments: ["Noor", "-onboardingFocusEditor", argument])
        #expect(options.focusEditorScreenshot == expected)
    }

    @Test func theDeviceIsParsed() {
        let options = OnboardingLaunchOptions(arguments: ["Noor", "-onboardingDevice", "Mac"])
        #expect(options.device == .mac)
        #expect(OnboardingLaunchOptions(arguments: ["Noor", "-onboardingDevice", "watch"]).device == nil)
    }

    @Test func aFlagWithNoValueIsIgnored() {
        let options = OnboardingLaunchOptions(arguments: ["Noor", "-onboardingFocusEditor"])
        #expect(options.focusEditorScreenshot == nil)
    }
}
#endif
