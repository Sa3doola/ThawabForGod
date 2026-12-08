//
//  HomeCard.swift
//  ThawabForGod
//

import SwiftUI

extension EnvironmentValues {
    /// The width class Home measured for itself (`AppBreakpoint.homeWidthClass`), handed down so
    /// a card can pick its padding without every section taking the class as a parameter.
    ///
    /// `HomeView` sets it from its one measurement; nothing else does. The default is `compact`,
    /// which is what a card drawn outside Home — a preview, a test host — should look like.
    @Entry var homeWidthClass: HomeWidthClass = .compact
}

/// One card on Home: its padding, its surface, an optional eyebrow and — when it does something —
/// a trailing chevron and press feedback.
///
/// **One chrome for every card**, because the cards were each put together by hand (P13): one
/// padded `.padding()`, the next `AppSpacing.md`, the moon tile its own literals. That drift is
/// invisible one card at a time and obvious on a screen of five.
///
/// **A tappable card says so** (P4). With an `action` the card is a `Button` in
/// `HomeCardButtonStyle`, carries a `chevron.forward` at its trailing edge — which flips in
/// right-to-left by itself, being a directional symbol — and is **one** accessibility element with
/// the button trait and the caller's hint, so VoiceOver reads the card once rather than
/// stopping on every line of it. Without an `action` it is a plain surface and claims none of
/// that.
///
/// The hero is not a `HomeCard`: its ground is the day ramp rather than `Surface`. It shares the
/// press style.
struct HomeCard<Content: View>: View {
    private let eyebrow: String?
    private let accessibilityHint: String?
    private let action: (() -> Void)?
    private let content: Content

    @Environment(\.homeWidthClass) private var widthClass
    @Environment(\.theme) private var theme

    /// A card that does something when tapped.
    ///
    /// - Parameters:
    ///   - eyebrow: a short kicker above the content, already localized.
    ///   - accessibilityHint: what tapping does, for VoiceOver — "Opens the Quran".
    init(
        eyebrow: String? = nil,
        accessibilityHint: String? = nil,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.eyebrow = eyebrow
        self.accessibilityHint = accessibilityHint
        self.action = action
        self.content = content()
    }

    /// A card that only shows something.
    init(eyebrow: String? = nil, @ViewBuilder content: () -> Content) {
        self.eyebrow = eyebrow
        self.accessibilityHint = nil
        self.action = nil
        self.content = content()
    }

    var body: some View {
        if let action {
            Button(action: action) {
                surface(showsChevron: true)
            }
            .buttonStyle(.homeCard)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(accessibilityHint ?? "")
        } else {
            surface(showsChevron: false)
        }
    }

    private func surface(showsChevron: Bool) -> some View {
        HStack(alignment: .center, spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                if let eyebrow {
                    Text(eyebrow)
                        .appFont(.caption, weight: .bold)
                        .textCase(.uppercase)
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if showsChevron {
                Image(systemName: "chevron.forward")
                    .appFont(.footnote, weight: .semibold)
                    .foregroundStyle(theme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(Self.padding(for: widthClass))
        // Fill whatever height the layout proposes, top-aligned, so two cards paired side by
        // side end at the same line. Inside Home's scroll view the proposal is the content's own
        // height, so a card on its own is exactly as tall as it needs.
        .frame(maxHeight: .infinity, alignment: .top)
        .appCard()
        .contentShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
    }
}

extension HomeCard {
    /// A card's inner padding by Home's width class: 16 on a phone, 24 from medium up.
    ///
    /// Static and free of the generic, so the rule can be tested without building a view. The
    /// phone keeps `lg` for the reason Home's page margin does: on a 375-point screen every point
    /// of inset is a point the words inside do not get.
    nonisolated static func padding(for widthClass: HomeWidthClass) -> CGFloat {
        switch widthClass {
        case .compact: AppSpacing.lg
        case .medium, .wide: AppSpacing.xl
        }
    }
}

#if DEBUG
/// The canvas around a set of Home components: the theme, the localization manager, the width
/// class and the reading direction a language implies.
///
/// `HomePreviewMatrix` builds whole Home screens from a seeded view model; a component needs none
/// of that, only the environment. The language sets the direction and the digits — never
/// `\.locale` by hand, which is `LocalizationManager`'s.
struct HomeComponentPreview<Content: View>: View {
    var widthClass: HomeWidthClass = .compact
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var typeSize: DynamicTypeSize = .large
    @ViewBuilder var content: (LocalizationManager) -> Content

    var body: some View {
        let store = InMemorySettingsStore()
        let localization = Self.localization(for: language, store: store)

        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                content(localization)
            }
            .padding(AppSpacing.homePageMargin(widthClass))
        }
        .background(Theme.fallback.background)
        .environment(\.homeWidthClass, widthClass)
        .environment(\.layoutDirection, language == .arabic ? .rightToLeft : .leftToRight)
        .themed(ThemeManager(settingsStore: store))
        .localized(localization)
        .preferredColorScheme(scheme)
        .dynamicTypeSize(typeSize)
    }

    /// Arabic previews read in Arabic-Indic digits, as the Arabic build does by default.
    private static func localization(for language: AppLanguage, store: InMemorySettingsStore) -> LocalizationManager {
        let manager = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )
        if language == .arabic { manager.select(numberSystem: .arabicIndic) }
        return manager
    }
}

/// Three cards: tappable with an eyebrow, tappable without, and a plain one — side by side at the
/// widths where Home pairs them.
private struct HomeCardSamples: View {
    let l10n: LocalizationManager

    @Environment(\.homeWidthClass) private var widthClass
    @Environment(\.theme) private var theme

    var body: some View {
        if widthClass == .compact {
            column
        } else {
            HStack(alignment: .top, spacing: AppSpacing.lg) { column }
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var column: some View {
        HomeCard(
            eyebrow: l10n.string(.quranContinueReading),
            accessibilityHint: l10n.string(.homeSectionContinueReading),
            action: {}
        ) {
            Text(verbatim: l10n.language == .arabic ? "الفاتحة · الآية ١" : "Al-Fatiha · verse 1")
                .appFont(.headline)
                .foregroundStyle(theme.textPrimary)
        }

        HomeCard(action: {}) {
            Text(l10n.string(.homeSectionIslamicCalendar))
                .appFont(.headline)
                .foregroundStyle(theme.textPrimary)
        }

        HomeCard {
            Text(l10n.string(.homeSectionLastActivity))
                .appFont(.headline)
                .foregroundStyle(theme.textPrimary)
        }
    }
}

#Preview("Compact, EN", traits: .fixedLayout(width: 390, height: 520)) {
    HomeComponentPreview(widthClass: .compact) { HomeCardSamples(l10n: $0) }
}

#Preview("Compact, AR", traits: .fixedLayout(width: 390, height: 520)) {
    HomeComponentPreview(widthClass: .compact, language: .arabic) { HomeCardSamples(l10n: $0) }
}

#Preview("Compact, AR, dark", traits: .fixedLayout(width: 390, height: 520)) {
    HomeComponentPreview(widthClass: .compact, language: .arabic, scheme: .dark) {
        HomeCardSamples(l10n: $0)
    }
}

#Preview("Medium, EN", traits: .fixedLayout(width: 700, height: 360)) {
    HomeComponentPreview(widthClass: .medium) { HomeCardSamples(l10n: $0) }
}

#Preview("Medium, AR", traits: .fixedLayout(width: 700, height: 360)) {
    HomeComponentPreview(widthClass: .medium, language: .arabic) { HomeCardSamples(l10n: $0) }
}

#Preview("Wide, EN", traits: .fixedLayout(width: 1100, height: 360)) {
    HomeComponentPreview(widthClass: .wide) { HomeCardSamples(l10n: $0) }
}

#Preview("Wide, AR", traits: .fixedLayout(width: 1100, height: 360)) {
    HomeComponentPreview(widthClass: .wide, language: .arabic) { HomeCardSamples(l10n: $0) }
}

#endif
