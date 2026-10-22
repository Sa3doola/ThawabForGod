//
//  OnboardingProgress.swift
//  ThawabForGod
//

import SwiftUI

// MARK: - Page indicator

/// The row of dots, the active one stretched into a capsule.
struct OnboardingPageIndicator: View {
    let count: Int
    let index: Int

    @Environment(\.theme) private var theme
    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { page in
                let isActive = page == index
                Capsule()
                    .fill(theme.textPrimary.opacity(isActive ? 1 : 0.3))
                    .frame(width: isActive ? 25 : 6, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(l10n.string(.onboardingPageOf, l10n.string(index + 1), l10n.string(count)))
    }
}

// MARK: - Phase rail

/// Three segments — Settings, Permissions, Features — that fill as the reader moves through
/// them, so a long first run says how much of it is left. New to the port; the kit had only dots.
///
/// Only the phases that have pages are drawn, so a What's New run of Features pages is a single
/// segment rather than two that can never fill. The segment being filled glows.
struct OnboardingPhaseRail<Page: OnboardingFlowPage>: View {
    let context: OnboardingContext<Page>

    @Environment(\.theme) private var theme
    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        let progress = context.phaseProgress
        let phases = OnboardingPhase.allCases.filter { progress[$0] != nil }
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            ForEach(phases, id: \.self) { phase in
                segment(phase, fraction: progress[phase] ?? 0, isCurrent: context.page.phase == phase)
            }
        }
        .animation(context.animation, value: context.index)
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel(phases: phases))
    }

    private func segment(_ phase: OnboardingPhase, fraction: Double, isCurrent: Bool) -> some View {
        VStack(spacing: AppSpacing.xs) {
            Capsule()
                .fill(theme.separator)
                .frame(height: 4)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(theme.accent)
                            .frame(width: proxy.size.width * fraction)
                            // The glow: a blurred copy of the fill, drawn only while filling.
                            .background {
                                Capsule()
                                    .fill(theme.accent)
                                    .blur(radius: 4)
                                    .opacity(isCurrent && !context.reduceMotion ? 0.6 : 0)
                            }
                    }
                }

            Text(l10n.string(phase.titleKey))
                .appFont(.caption, weight: isCurrent ? .semibold : .regular)
                .foregroundStyle(isCurrent ? theme.textPrimary : theme.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    /// "Permissions, part 2 of 3" on a phase page; on Welcome and Ready the page indicator
    /// beside the rail already says where the reader is, so the rail names nothing.
    private func accessibilityLabel(phases: [OnboardingPhase]) -> String {
        guard let phase = context.page.phase, let position = phases.firstIndex(of: phase) else { return "" }
        return l10n.string(
            .onboardingPhaseRailLabel,
            l10n.string(phase.titleKey),
            l10n.string(position + 1),
            l10n.string(phases.count)
        )
    }
}
