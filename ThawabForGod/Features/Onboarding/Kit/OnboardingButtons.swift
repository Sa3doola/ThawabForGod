//
//  OnboardingButtons.swift
//  ThawabForGod
//

import SwiftUI

// MARK: - Style

/// The two weights of button the onboarding uses.
enum OnboardingButtonProminence {
    /// Continue and Start: the one thing to do next.
    case primary
    /// Back, Close and Skip.
    case secondary
}

extension View {
    /// Liquid Glass on iOS and macOS 26, the bordered styles it replaced before that (K1).
    ///
    /// One modifier rather than an `#available` at each button, so the fallback is decided once
    /// and every button on every OS version agrees with its neighbours.
    func onboardingButtonStyle(_ prominence: OnboardingButtonProminence) -> some View {
        modifier(OnboardingButtonStyleModifier(prominence: prominence))
    }
}

private struct OnboardingButtonStyleModifier: ViewModifier {
    let prominence: OnboardingButtonProminence

    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        styled(content)
            .tint(prominence == .primary ? theme.accent : theme.textPrimary)
    }

    @ViewBuilder
    private func styled(_ content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            switch prominence {
            case .primary: content.buttonStyle(.glassProminent)
            case .secondary: content.buttonStyle(.glass)
            }
        } else {
            switch prominence {
            case .primary: content.buttonStyle(.borderedProminent)
            case .secondary: content.buttonStyle(.bordered)
            }
        }
    }
}

// MARK: - Buttons

/// Continue, or Start on the last page.
struct OnboardingPrimaryButton<Page: OnboardingFlowPage>: View {
    let context: OnboardingContext<Page>
    var maxWidth: CGFloat = 320

    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        Button(action: context.advance) {
            Text(l10n.string(context.isLast ? .onboardingFinish : .onboardingContinue))
                .appFont(.headline, weight: .semibold)
                .contentTransition(.interpolate)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .onboardingButtonStyle(.primary)
        .controlSize(.large)
        .frame(maxWidth: maxWidth)
        .keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("onboarding.primary")
        .animation(context.animation, value: context.isLast)
    }
}

/// A round Back button, which becomes Close on the first page when dismissing is allowed.
/// `chevron.backward` mirrors itself in Arabic.
struct OnboardingBackButton<Page: OnboardingFlowPage>: View {
    let context: OnboardingContext<Page>

    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        Button(action: context.goBack) {
            Image(systemName: context.isFirst ? "xmark" : "chevron.backward")
                .appFont(.body, weight: .semibold)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 24, height: 24)
        }
        .onboardingButtonStyle(.secondary)
        .buttonBorderShape(.circle)
        .accessibilityLabel(l10n.string(context.isFirst ? .onboardingClose : .onboardingBack))
        .keyboardShortcut(context.isFirst ? .cancelAction : nil)
    }
}

/// Back (or Close) on the leading side, Skip on the trailing side.
struct OnboardingTopBar<Page: OnboardingFlowPage>: View {
    let context: OnboardingContext<Page>
    var showsBackButton = true

    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        HStack {
            if showsBackButton && context.showsBackButton {
                OnboardingBackButton(context: context)
                    .transition(.opacity.combined(with: .scale(0.8)))
            }

            Spacer(minLength: 0)

            if context.showsSkipButton {
                Button(action: context.skip) {
                    Text(l10n.string(.onboardingSkip))
                        .appFont(.body, weight: .medium)
                }
                .onboardingButtonStyle(.secondary)
                .accessibilityIdentifier("onboarding.skip")
                .transition(.opacity.combined(with: .scale(0.8)))
            }
        }
        .animation(context.animation, value: context.index)
    }
}
