//
//  HomeSectionHeader.swift
//  ThawabForGod
//

import SwiftUI

/// The heading above a group of cards on Home — "Shortcuts", "Recent activity" — with an optional
/// accessory at its trailing edge.
///
/// **`title3` semibold, a step above a card's `headline` title**, because a header sits *above*
/// cards and has to outrank what is inside them; at `headline` the two read as one level (§4.2).
/// It carries the header trait so VoiceOver's rotor can jump between sections.
///
/// The accessory is for something that belongs to the section — the place a set of times is for,
/// a count. It is not where "Customize" goes: that edits the whole of Home, and hiding one section
/// must not take the only way into the editor with it (P14).
struct HomeSectionHeader<Accessory: View>: View {
    private let title: String
    private let accessory: Accessory

    @Environment(\.theme) private var theme

    init(_ title: String, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
            Text(title)
                .appFont(.title3, weight: .semibold)
                .foregroundStyle(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)

            accessory
        }
    }
}

extension HomeSectionHeader where Accessory == EmptyView {
    /// A heading and nothing beside it.
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

#if DEBUG
private struct HomeSectionHeaderSamples: View {
    let l10n: LocalizationManager

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HomeSectionHeader(l10n.string(.homeSectionShortcuts))
            HomeCard {
                Text(l10n.string(.homeSectionShortcuts))
                    .appFont(.headline)
                    .foregroundStyle(theme.textPrimary)
            }
        }

        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HomeSectionHeader(l10n.string(.homeSectionLastActivity)) {
                Text(l10n.string(3))
                    .appFont(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(theme.textSecondary)
            }
            HomeCard(action: {}) {
                Text(l10n.string(.homeSectionLastActivity))
                    .appFont(.headline)
                    .foregroundStyle(theme.textPrimary)
            }
        }
    }
}

#Preview("Compact, EN", traits: .fixedLayout(width: 390, height: 360)) {
    HomeComponentPreview(widthClass: .compact) { HomeSectionHeaderSamples(l10n: $0) }
}

#Preview("Compact, AR", traits: .fixedLayout(width: 390, height: 360)) {
    HomeComponentPreview(widthClass: .compact, language: .arabic) { HomeSectionHeaderSamples(l10n: $0) }
}

#Preview("Compact, AR, dark", traits: .fixedLayout(width: 390, height: 360)) {
    HomeComponentPreview(widthClass: .compact, language: .arabic, scheme: .dark) {
        HomeSectionHeaderSamples(l10n: $0)
    }
}

#Preview("Medium, EN", traits: .fixedLayout(width: 700, height: 360)) {
    HomeComponentPreview(widthClass: .medium) { HomeSectionHeaderSamples(l10n: $0) }
}

#Preview("Medium, AR", traits: .fixedLayout(width: 700, height: 360)) {
    HomeComponentPreview(widthClass: .medium, language: .arabic) { HomeSectionHeaderSamples(l10n: $0) }
}

#Preview("Wide, EN", traits: .fixedLayout(width: 1100, height: 360)) {
    HomeComponentPreview(widthClass: .wide) { HomeSectionHeaderSamples(l10n: $0) }
}

#Preview("Wide, AR", traits: .fixedLayout(width: 1100, height: 360)) {
    HomeComponentPreview(widthClass: .wide, language: .arabic) { HomeSectionHeaderSamples(l10n: $0) }
}
#endif
