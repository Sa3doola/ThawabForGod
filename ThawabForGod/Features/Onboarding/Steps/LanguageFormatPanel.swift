//
//  LanguageFormatPanel.swift
//  ThawabForGod
//

import SwiftUI

/// Step ① — language and format (plan §2, D4).
///
/// **The language is the system's, so the cards can only send the reader there.** Their own
/// language is checked; the other one mirrors the mini Home into its direction for a moment — a
/// preview of what the relaunch will look like — and then a sheet explains how to switch, with
/// *Open Settings* saving this page so the relaunched app resumes here. Digits and the hour cycle
/// are the app's own and change the preview at once, rolling the times into the new form.
struct LanguageFormatPanel: View {
    @Bindable var viewModel: OnboardingViewModel
    let coordinator: OnboardingCoordinator

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @State private var isShowingSwitchSheet = false

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            HStack(spacing: AppSpacing.md) {
                ForEach([AppLanguage.arabic, .english], id: \.self) { language in
                    LanguageCard(
                        language: language,
                        isCurrent: language == viewModel.currentLanguage,
                        isConsidered: language == viewModel.pendingLanguage
                    ) {
                        withAnimation(.smooth) { viewModel.consider(language: language) }
                    }
                }
            }

            formatPicker(
                label: .numbersLabel,
                selection: Binding(get: { viewModel.numberSystem }, set: { new in
                    withAnimation(.snappy) { viewModel.select(numberSystem: new) }
                }),
                options: NumberSystem.allCases
            )

            formatPicker(
                label: .clockLabel,
                selection: Binding(get: { viewModel.clockFormat }, set: { new in
                    withAnimation(.snappy) { viewModel.select(clockFormat: new) }
                }),
                options: ClockFormat.allCases
            )
        }
        .frame(maxWidth: 420)
        // A beat after the tap, so the mirrored preview is seen before the sheet covers it.
        .task(id: viewModel.pendingLanguage) {
            guard viewModel.pendingLanguage != nil else { return }
            try? await Task.sleep(for: .milliseconds(900))
            isShowingSwitchSheet = true
        }
        .sheet(isPresented: $isShowingSwitchSheet, onDismiss: { viewModel.cancelLanguageSwitch() }) {
            if let language = viewModel.pendingLanguage {
                LanguageSwitchSheet(
                    language: language,
                    current: viewModel.currentLanguage,
                    openSettings: {
                        coordinator.prepareToResume()
                        isShowingSwitchSheet = false
                    },
                    keep: { isShowingSwitchSheet = false }
                )
            }
        }
    }

    private func formatPicker<Option: Hashable & Identifiable>(
        label: L10nKey,
        selection: Binding<Option>,
        options: [Option]
    ) -> some View where Option: SettingsLabelled {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(l10n.string(label))
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(theme.textPrimary)
            Picker(selection: selection) {
                ForEach(options) { option in
                    Text(l10n.string(option.labelKey)).tag(option)
                }
            } label: {
                Text(l10n.string(label))
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

/// A choice with a label in the String Catalog — the format pickers' options.
protocol SettingsLabelled {
    var labelKey: L10nKey { get }
}

extension NumberSystem: SettingsLabelled {}
extension ClockFormat: SettingsLabelled {}

/// One language: its own name large, so a reader can find theirs whatever the screen is in, and
/// its name in the current language beneath.
private struct LanguageCard: View {
    let language: AppLanguage
    let isCurrent: Bool
    let isConsidered: Bool
    let action: () -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.xxs) {
                Text(l10n.string(language == .arabic ? .languageArabicNative : .languageEnglishNative))
                    .appFont(.title3, weight: .semibold)
                    .foregroundStyle(theme.textPrimary)
                Text(l10n.string(language.labelKey))
                    .appFont(.footnote)
                    .foregroundStyle(theme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(.vertical, AppSpacing.sm)
            .background(isCurrent ? theme.accent.opacity(0.12) : theme.surface, in: .rect(cornerRadius: AppRadius.md))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.md)
                    .strokeBorder(isCurrent || isConsidered ? theme.accent : theme.separator, lineWidth: isCurrent ? 2 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if isCurrent {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(theme.accent)
                        .padding(AppSpacing.xs)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect(cornerRadius: AppRadius.md))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityIdentifier("onboarding.language.\(language.rawValue)")
    }
}

/// How to switch: iOS opens this app's page in Settings; the Mac names the path.
private struct LanguageSwitchSheet: View {
    let language: AppLanguage
    let current: AppLanguage
    let openSettings: () -> Void
    let keep: () -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            Image(systemName: "globe")
                .appFont(.largeTitle)
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)

            Text(l10n.string(.onboardingLanguageSwitchTitle))
                .appFont(.title2, weight: .bold)
                .foregroundStyle(theme.textPrimary)

            Text(l10n.string(
                OnboardingSystemSettings.explainsPath ? .onboardingLanguageSwitchBodyMac : .onboardingLanguageSwitchBody,
                l10n.string(language.labelKey)
            ))
            .appFont(.body)
            .foregroundStyle(theme.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: AppSpacing.sm) {
                Button {
                    openSettings()
                    if let url = OnboardingSystemSettings.languageURL { openURL(url) }
                } label: {
                    Text(l10n.string(.onboardingLanguageSwitchOpen))
                        .appFont(.headline, weight: .semibold)
                        .frame(maxWidth: .infinity)
                }
                .onboardingButtonStyle(.primary)
                .controlSize(.large)
                .accessibilityIdentifier("onboarding.language.openSettings")

                Button(action: keep) {
                    Text(l10n.string(.onboardingLanguageSwitchKeep, l10n.string(current.labelKey)))
                        .appFont(.body)
                        .frame(maxWidth: .infinity)
                }
                .onboardingButtonStyle(.secondary)
                .controlSize(.large)
            }
            .frame(maxWidth: 360)
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: 480)
        .presentationDetents([.medium, .large])
        .background(theme.background)
    }
}
