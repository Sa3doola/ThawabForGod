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
    var focus: OnboardingFocus = .none
    let phase: OnboardingPhase?

    var screenshotImage: Image? { Image("Onboarding/Preview/\(screenshotName)", bundle: .main) }
}

extension OnboardingContent where Page == OnboardingPreviewPage {
    /// Welcome, then one page per phase, so the rail is seen empty, filling and full. The Quran
    /// and Adhkar focuses are the kit's zooms restated as corners; the phone's Permissions page is
    /// a two-stop camera path with a spotlight on the next-prayer card, so a preview shows both.
    static let preview = OnboardingContent(
        phone: pages(
            device: "phone",
            permissionsFocus: .stops([
                .init(
                    focus: .rect(UnitRect(x: 0.04, y: 0.25, w: 0.92, h: 0.28), padding: 0.02, spotlight: true),
                    hold: .seconds(1.6)
                ),
                .init(focus: .corner(.bottom, scale: 1.4), hold: .seconds(1.6)),
            ]),
            quranFocus: .corner(.top, scale: 1.3),
            adhkarFocus: .corner(.top, scale: 1.25)
        ),
        pad: pages(
            device: "pad",
            permissionsFocus: .none,
            quranFocus: .corner(.topRight, scale: 1.3),
            adhkarFocus: .corner(UnitPosition(x: 0.6, y: 0.08), scale: 1.5)
        ),
        mac: pages(
            device: "mac",
            permissionsFocus: .none,
            quranFocus: .corner(UnitPosition(x: 0.58, y: 0), scale: 1.5),
            adhkarFocus: .corner(UnitPosition(x: 0.55, y: 0), scale: 1.6)
        )
    )

    private static func pages(
        device: String,
        permissionsFocus: OnboardingFocus,
        quranFocus: OnboardingFocus,
        adhkarFocus: OnboardingFocus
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
                screenshotName: "\(device)-home", focus: permissionsFocus, phase: .permissions
            ),
            OnboardingPreviewPage(
                id: "quran", title: .quranTitle, subtitle: .onboardingPrivacyBody,
                screenshotName: "\(device)-quran", focus: quranFocus, phase: .features
            ),
            OnboardingPreviewPage(
                id: "adhkar", title: .adhkarTitle, subtitle: .onboardingNotificationsBody,
                screenshotName: "\(device)-adhkar", focus: adhkarFocus, phase: .features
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
    /// Where the flow opens, so a still preview can show a focused page.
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
