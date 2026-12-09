//
//  ContinueReadingSection.swift
//  ThawabForGod
//

import SwiftUI

/// Where the reader stopped in the Quran, as one tappable card.
///
/// Drawn only when there is a position; the caller decides that, since a card saying "continue"
/// over nothing is worse than no card.
///
/// **On glass at the soft step** (Addendum A, T18). At medium it pairs with the Moon and occasions
/// card, which stays solid until the owner decides D9 — the 700-point previews below show the
/// pair for exactly that.
struct ContinueReadingSection: View {
    let reading: HomeViewModel.ContinueReading
    let open: (AppRoute) -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        HomeCard(
            eyebrow: l10n.string(.quranContinueReading),
            accessibilityHint: l10n.string(.quranContinueReading),
            surface: .glass(.soft),
            action: { open(.quranContinue) }
        ) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: "book")
                    .appFont(.footnote, weight: .semibold)
                    .foregroundStyle(theme.accent)
                    .frame(width: AppSpacing.xxl, height: AppSpacing.xxl)
                    // The strongest wash, so the glyph's ground still reads on a tinted card.
                    .background(theme.accent.opacity(AppGlassTint.strong.opacity), in: .circle)

                Text(place)
                    .appFont(.headline)
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("home.continueReading")
    }

    /// `Al-Kahf — Verse 40`, or the verse alone where the chapter's name is not known.
    private var place: String {
        let verse = "\(l10n.string(.quranVerseLabel)) \(l10n.string(reading.reference.verse, grouped: false))"
        guard let name = reading.surahName else { return verse }
        return l10n.string(.homeReadingPlace, name, verse)
    }
}

#if DEBUG
/// The card at a width. At medium it is drawn beside the solid Moon and occasions card, as Home
/// pairs them, so D9 can be decided by looking; at wide it is half the page.
private struct ContinueReadingPreview: View {
    let width: CGFloat
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var typeSize: DynamicTypeSize = .large
    var rendering: AppGlassRendering?

    var body: some View {
        let widthClass = AppBreakpoint.homeWidthClass(width: width, isAccessibilitySize: typeSize.isAccessibilitySize)
        let (model, calendar, _) = HomePreviewMatrix.model(language: language)

        HomeComponentPreview(widthClass: widthClass, language: language, scheme: scheme, typeSize: typeSize) { _ in
            if let reading = model.continueReading {
                switch widthClass {
                case .compact:
                    ContinueReadingSection(reading: reading, open: { _ in })
                case .medium:
                    HStack(alignment: .top, spacing: HomeFlowPlan.cardGap(widthClass)) {
                        ContinueReadingSection(reading: reading, open: { _ in })
                        IslamicCalendarSection(calendar: calendar, day: calendar.today, open: { _ in })
                    }
                    .fixedSize(horizontal: false, vertical: true)
                case .wide:
                    HStack(alignment: .top, spacing: HomeFlowPlan.cardGap(widthClass)) {
                        ContinueReadingSection(reading: reading, open: { _ in })
                        Color.clear
                    }
                }
            }
        }
        .environment(\.appGlassRenderingOverride, rendering)
    }
}

#Preview("Compact, EN", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390)
}

#Preview("Compact, EN, dark", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390, scheme: .dark)
}

#Preview("Compact, AR", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390, language: .arabic)
}

#Preview("Compact, AR, dark", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390, language: .arabic, scheme: .dark)
}

#Preview("Medium pair (D9), EN", traits: .fixedLayout(width: 700, height: 220)) {
    ContinueReadingPreview(width: 700)
}

#Preview("Medium pair (D9), EN, dark", traits: .fixedLayout(width: 700, height: 220)) {
    ContinueReadingPreview(width: 700, scheme: .dark)
}

#Preview("Medium pair (D9), AR", traits: .fixedLayout(width: 700, height: 220)) {
    ContinueReadingPreview(width: 700, language: .arabic)
}

#Preview("Medium pair (D9), AR, dark", traits: .fixedLayout(width: 700, height: 220)) {
    ContinueReadingPreview(width: 700, language: .arabic, scheme: .dark)
}

#Preview("Wide, EN", traits: .fixedLayout(width: 1100, height: 200)) {
    ContinueReadingPreview(width: 1100)
}

#Preview("Wide, EN, dark", traits: .fixedLayout(width: 1100, height: 200)) {
    ContinueReadingPreview(width: 1100, scheme: .dark)
}

#Preview("Wide, AR", traits: .fixedLayout(width: 1100, height: 200)) {
    ContinueReadingPreview(width: 1100, language: .arabic)
}

#Preview("Wide, AR, dark", traits: .fixedLayout(width: 1100, height: 200)) {
    ContinueReadingPreview(width: 1100, language: .arabic, scheme: .dark)
}

#Preview("Compact, AX5, AR", traits: .fixedLayout(width: 390, height: 600)) {
    ContinueReadingPreview(width: 390, language: .arabic, typeSize: .accessibility5)
}

#Preview("Material, EN", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390, rendering: .material)
}

#Preview("Material, AR", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390, language: .arabic, rendering: .material)
}

#Preview("Solid, EN", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390, rendering: .solid)
}

#Preview("Solid, AR", traits: .fixedLayout(width: 390, height: 200)) {
    ContinueReadingPreview(width: 390, language: .arabic, rendering: .solid)
}
#endif
