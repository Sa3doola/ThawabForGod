//
//  OnboardingStepPanel.swift
//  ThawabForGod
//

import SwiftUI

/// What a page asks, drawn under its copy by the kit's layouts — one leaf per interactive kind
/// (plan §3.1, `Steps/`). Pages that only show draw nothing here.
///
/// These are today's steps re-hosted (O3.5): the same view model, the same outcomes — skipped is
/// still not denied, typed coordinates still work — now inside the paged flow. O4, O6 and O7
/// replace them page by page with the designed versions.
struct OnboardingStepPanel: View {
    let page: OnboardingPage
    let viewModel: OnboardingViewModel
    let coordinator: OnboardingCoordinator
    @Binding var ripple: ThemeRippleEvent?

    var body: some View {
        switch page.kind {
        case .languageFormat:
            LanguageFormatPanel(viewModel: viewModel, coordinator: coordinator)
        case .theme:
            ThemePanel(viewModel: viewModel, ripple: $ripple)
        case .welcome:
            WelcomePromises()
        case .location:
            LocationPanel(viewModel: viewModel)
        case .calculationMethod:
            CalculationMethodPickers(viewModel: viewModel)
                .frame(maxWidth: 420)
        case .notifications:
            NotificationsPanel(viewModel: viewModel)
        case .loginItem:
            LoginItemPanel(viewModel: viewModel)
        case .feature, .widgets, .ready:
            // Showcases for now; O6–O8 give them their own.
            EmptyView()
        }
    }
}

// MARK: - Welcome

private struct WelcomePromises: View {
    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            OnboardingPromiseRow(
                symbol: "wifi.slash",
                title: l10n.string(.onboardingOfflineTitle),
                message: l10n.string(.onboardingOfflineBody)
            )
            OnboardingPromiseRow(
                symbol: "lock.shield",
                title: l10n.string(.onboardingPrivacyTitle),
                message: l10n.string(.onboardingPrivacyBody)
            )
        }
        .frame(maxWidth: 420, alignment: .leading)
    }
}

// MARK: - Location

private struct LocationPanel: View {
    let viewModel: OnboardingViewModel

    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        switch viewModel.state.location {
        case .granted where viewModel.state.hasLocation && viewModel.state.draft.city == nil:
            OnboardingConfirmation(message: l10n.string(.onboardingLocationGranted))

        // Granted with no fix, or refused: the city list, then typed coordinates under Other.
        case .granted, .denied:
            VStack(spacing: AppSpacing.md) {
                OfflineCityPicker(viewModel: viewModel)
                if viewModel.showsManualCoordinates {
                    ManualCoordinatesForm(viewModel: viewModel)
                }
            }
            .frame(maxWidth: 420)

        case .notRequested, .skipped:
            Button {
                Task { await viewModel.requestLocationPermission() }
            } label: {
                Text(l10n.string(.onboardingLocationAllow))
                    .appFont(.body, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .onboardingButtonStyle(.secondary)
            .controlSize(.large)
            .frame(maxWidth: 320)
            .disabled(viewModel.isRequestingPermission)
        }
    }
}

/// A handful of cities from the bundled list and *Other* (plan D7), as chips that wrap.
private struct OfflineCityPicker: View {
    let viewModel: OnboardingViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(l10n.string(.onboardingCityTitle))
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(theme.textPrimary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: AppSpacing.sm)], spacing: AppSpacing.sm) {
                ForEach(viewModel.cityChoices) { city in
                    chip(
                        title: city.name(in: l10n.language),
                        isSelected: viewModel.state.draft.city == city && !viewModel.showsManualCoordinates
                    ) {
                        viewModel.select(city: city)
                    }
                }
                chip(title: l10n.string(.onboardingCityOther), isSelected: viewModel.showsManualCoordinates) {
                    viewModel.chooseManualCoordinates()
                }
            }
        }
    }

    private func chip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.xs) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .appFont(.footnote, weight: .bold)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .appFont(.callout, weight: isSelected ? .semibold : .regular)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(isSelected ? theme.accent : theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 36)
            .padding(.horizontal, AppSpacing.sm)
            .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: .capsule)
            .overlay {
                Capsule().strokeBorder(isSelected ? theme.accent : theme.separator, lineWidth: 1)
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Notifications

private struct NotificationsPanel: View {
    let viewModel: OnboardingViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        switch viewModel.state.notifications {
        case .granted:
            OnboardingConfirmation(message: l10n.string(.onboardingNotificationsGranted))

        case .denied:
            Text(l10n.string(.onboardingNotificationsDeniedBody))
                .appFont(.callout)
                .foregroundStyle(theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

        case .notRequested, .skipped:
            Button {
                Task { await viewModel.requestNotificationPermission() }
            } label: {
                Text(l10n.string(.onboardingNotificationsAllow))
                    .appFont(.body, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .onboardingButtonStyle(.secondary)
            .controlSize(.large)
            .frame(maxWidth: 320)
            .disabled(viewModel.isRequestingPermission)
        }
    }
}

// MARK: - Login item (Mac)

private struct LoginItemPanel: View {
    let viewModel: OnboardingViewModel

    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        Toggle(isOn: Binding(
            get: { viewModel.launchesAtLogin },
            set: { viewModel.setLaunchAtLogin($0) }
        )) {
            Text(l10n.string(.onboardingLoginItemToggle))
                .appFont(.body)
        }
        .fixedSize()
    }
}
