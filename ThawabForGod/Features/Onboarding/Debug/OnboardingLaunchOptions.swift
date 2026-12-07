//
//  OnboardingLaunchOptions.swift
//  ThawabForGod
//

#if DEBUG
import Foundation

/// Launch arguments for onboarding's developer tools, in the pattern of `QuranLaunchOptions`:
/// **DEBUG only**, read from the process's arguments rather than from `UserDefaults`, because they
/// are a scripted launch's and not preferences.
///
///     -onboardingFocusEditor phone-home -onboardingDevice phone
///     -onboardingReset YES -onboardingPage theme
///
///     -screenshotMode YES -appearance dark -onboardingOpen noor://hadith
nonisolated struct OnboardingLaunchOptions: Equatable, Sendable {
    /// `-onboardingFocusEditor <screenshot>`: open the focus editor on that screenshot instead of
    /// the app. Looked for under the asset catalog's `Onboarding/` folder, so `Preview/phone-home`
    /// finds the O1 mock; a name already starting `Onboarding/` is used as it is.
    var focusEditorScreenshot: String?
    /// `-onboardingDevice phone|pad|mac`: the mockup the editor draws. Defaults to this device.
    var device: OnboardingDevice?

    /// `-onboardingReset YES`: forget that onboarding was ever finished, so this launch is a first
    /// run — for the onboarding UI tests, which cannot reinstall the app between cases. Clears
    /// the flow's own keys only; no preference is touched.
    var resetsOnboarding = false

    /// `-onboardingPage <id>`: open the run on that catalog page — for looking at one page, and
    /// for UI tests that start mid-run. Ignored if the page is not in this run.
    var startPageID: String?

    /// `-screenshotMode YES`: the fixed day, place and data the onboarding screenshots are taken
    /// in (`OnboardingScreenshotMode`). Not `-onboarding…`-prefixed, as the plan names it.
    var screenshotMode = false
    /// `-appearance light|dark`: with `-screenshotMode`, the appearance for this launch only.
    var appearance: AppearanceOverride?
    /// `-onboardingOpen noor://…`: a link to open once Home is up — how a screenshot run reaches
    /// each screen.
    var openLink: DeepLink?
    /// `-onboardingSettingsRoute prayerTimes`: a Settings screen to push after `openLink`, for the
    /// screens no link reaches.
    var settingsRoute: SettingsRoute?

    /// The options this process was launched with.
    static let current = OnboardingLaunchOptions(arguments: ProcessInfo.processInfo.arguments)

    init(arguments: [String]) {
        var values: [String: String] = [:]
        for (index, argument) in arguments.enumerated()
        where argument.hasPrefix("-onboarding") && index + 1 < arguments.count {
            values[String(argument.dropFirst())] = arguments[index + 1]
        }

        focusEditorScreenshot = values["onboardingFocusEditor"].map { name in
            name.hasPrefix("Onboarding/") ? name : "Onboarding/\(name)"
        }
        startPageID = values["onboardingPage"]
        openLink = values["onboardingOpen"].flatMap(URL.init(string:)).flatMap(DeepLink.init(url:))
        settingsRoute = values["onboardingSettingsRoute"].flatMap(SettingsRoute.init(rawValue:))
        // The two options the plan names without the prefix.
        for (index, argument) in arguments.enumerated() where index + 1 < arguments.count {
            let value = arguments[index + 1].lowercased()
            switch argument {
            case "-screenshotMode": screenshotMode = ["yes", "true", "1"].contains(value)
            case "-appearance": appearance = AppearanceOverride(rawValue: value)
            default: break
            }
        }
        resetsOnboarding = ["yes", "true", "1"].contains(values["onboardingReset"]?.lowercased() ?? "")
        device = switch values["onboardingDevice"]?.lowercased() {
        case "phone": .phone
        case "pad": .pad
        case "mac": .mac
        default: nil
        }
    }
}
#endif
