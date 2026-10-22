//
//  OnboardingPreviewSupport.swift
//  ThawabForGod
//

#if DEBUG
import SwiftUI

/// A page for the kit's previews: the AnimationOnboarding mock screenshots
/// (`Assets.xcassets/Onboarding/Preview`) under copy the app already has, so the previews add no
/// strings of their own. Replaced by the catalog's `OnboardingPage` from O3, and the screenshots
/// by the generated ones from O5.
struct OnboardingPreviewPage: OnboardingFlowPage {
    let id: String
    let title: L10nKey
    let subtitle: L10nKey
    let screenshotName: String
    var zoom: OnboardingZoom = .none
    let phase: OnboardingPhase?

    var screenshot: Image? { Image("Onboarding/Preview/\(screenshotName)", bundle: .main) }
}

extension OnboardingContent where Page == OnboardingPreviewPage {
    /// Welcome, then one page per phase, so the rail is seen empty, filling and full. The zooms
    /// are the kit's own, tuned to these screenshots.
    static let preview = OnboardingContent(
        phone: pages(
            device: "phone",
            quranZoom: OnboardingZoom(scale: 1.3, anchor: UnitPoint(x: 0.5, y: -0.02)),
            adhkarZoom: OnboardingZoom(scale: 1.25, anchor: UnitPoint(x: 0.5, y: -0.02))
        ),
        pad: pages(
            device: "pad",
            quranZoom: OnboardingZoom(scale: 1.3, anchor: .topTrailing),
            adhkarZoom: OnboardingZoom(scale: 1.5, anchor: UnitPoint(x: 0.6, y: 0.08))
        ),
        mac: pages(
            device: "mac",
            quranZoom: OnboardingZoom(scale: 1.5, anchor: UnitPoint(x: 0.58, y: -0.02)),
            adhkarZoom: OnboardingZoom(scale: 1.6, anchor: UnitPoint(x: 0.55, y: -0.02))
        )
    )

    private static func pages(
        device: String,
        quranZoom: OnboardingZoom,
        adhkarZoom: OnboardingZoom
    ) -> [OnboardingPreviewPage] {
        [
            OnboardingPreviewPage(
                id: "welcome", title: .onboardingWelcomeTitle, subtitle: .onboardingWelcomeBody,
                screenshotName: "\(device)-home", phase: nil
            ),
            OnboardingPreviewPage(
                id: "settings", title: .onboardingOfflineTitle, subtitle: .onboardingOfflineBody,
                screenshotName: "\(device)-home", phase: .settings
            ),
            OnboardingPreviewPage(
                id: "permissions", title: .homeTitle, subtitle: .onboardingLocationBody,
                screenshotName: "\(device)-home", phase: .permissions
            ),
            OnboardingPreviewPage(
                id: "quran", title: .quranTitle, subtitle: .onboardingPrivacyBody,
                screenshotName: "\(device)-quran", zoom: quranZoom, phase: .features
            ),
            OnboardingPreviewPage(
                id: "adhkar", title: .adhkarTitle, subtitle: .onboardingNotificationsBody,
                screenshotName: "\(device)-adhkar", zoom: adhkarZoom, phase: .features
            ),
        ]
    }
}

/// One preview variant: which way the copy reads, which appearance, and whether Reduce Motion
/// is on.
struct OnboardingPreviewVariant {
    var layoutDirection: LayoutDirection = .leftToRight
    var colorScheme: ColorScheme = .light
    var reduceMotion = false
    /// Where the flow opens, so a still preview can show a zoomed page.
    var startIndex = 0

    static let english = OnboardingPreviewVariant()
    static let englishDark = OnboardingPreviewVariant(colorScheme: .dark)
    static let arabic = OnboardingPreviewVariant(layoutDirection: .rightToLeft)
    static let arabicDark = OnboardingPreviewVariant(layoutDirection: .rightToLeft, colorScheme: .dark)
    static let reducedMotion = OnboardingPreviewVariant(reduceMotion: true)
}

/// Hosts a layout in a preview: owns the page index the flow binds to, and supplies the theme,
/// the localization manager and the variant's environment.
///
/// The Arabic variants mirror the layout and set the locale. The *copy* follows the canvas's own
/// language (Canvas Device Settings → Locale), because `LocalizationManager` reads the main
/// bundle in the language the process launched in, as the app does.
struct OnboardingPreviewHost<Layout: View>: View {
    let variant: OnboardingPreviewVariant
    @ViewBuilder let layout: (Binding<Int>) -> Layout

    @State private var index: Int
    @State private var themeManager: ThemeManager
    @State private var l10n: LocalizationManager

    init(_ variant: OnboardingPreviewVariant, @ViewBuilder layout: @escaping (Binding<Int>) -> Layout) {
        self.variant = variant
        self.layout = layout
        let store = InMemorySettingsStore()
        _index = State(initialValue: variant.startIndex)
        _themeManager = State(initialValue: ThemeManager(settingsStore: store))
        _l10n = State(initialValue: LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService()
        ))
    }

    var body: some View {
        layout($index)
            .themed(themeManager)
            .localized(l10n)
            .environment(\.layoutDirection, variant.layoutDirection)
            .environment(\.locale, Locale(identifier: variant.layoutDirection == .rightToLeft ? "ar" : "en"))
            .environment(\.colorScheme, variant.colorScheme)
            .onboardingConfiguration(configuration)
    }

    private var configuration: OnboardingConfiguration {
        var configuration = OnboardingConfiguration.default
        configuration.reducesMotion = variant.reduceMotion
        return configuration
    }
}
#endif
