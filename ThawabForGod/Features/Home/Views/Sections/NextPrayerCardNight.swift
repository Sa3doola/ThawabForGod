//
//  NextPrayerCardNight.swift
//  ThawabForGod
//

import SwiftUI

/// Tonight's two divisions — the middle of the night and the start of its last third — as two
/// chips under the six markers (ref 1).
///
/// Chips rather than a second strip, because they are not markers on the day's timeline: they are
/// two facts about the night, and a row of two small pills says so without competing with the six
/// tiles above. Side by side when they fit; stacked when they do not, and always stacked at an
/// accessibility size, where each chip needs the whole width.
///
/// The night is the one `HomeViewModel.night` resolves — tonight's, even after Isha when the strip
/// has turned over to tomorrow, and the previous night's until Fajr.
struct NightTimeChips: View {
    let night: NightTimes
    let timeZone: TimeZone

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            column
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.sm) { chips }
                column
            }
        }
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) { chips }
    }

    @ViewBuilder
    private var chips: some View {
        NightTimeChip(symbol: "moon.stars", key: .middleOfNightLabel, date: night.middleOfNight, timeZone: timeZone)
        NightTimeChip(symbol: "sparkles", key: .lastThirdOfNightLabel, date: night.lastThirdOfNight, timeZone: timeZone)
    }
}

/// One chip: a symbol, what the time is, and the time.
private struct NightTimeChip: View {
    let symbol: String
    let key: L10nKey
    let date: Date
    let timeZone: TimeZone

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xs) {
            Image(systemName: symbol)
                .imageScale(.small)
                .foregroundStyle(theme.textSecondary)
            Text(l10n.string(key))
                .appFont(.caption)
                .foregroundStyle(theme.textSecondary)
            Text(l10n.timeString(date, in: timeZone))
                .appFont(.caption, weight: .semibold)
                .foregroundStyle(theme.textPrimary)
                .monospacedDigit()
        }
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.xs)
        .background(theme.surface, in: .capsule(style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
