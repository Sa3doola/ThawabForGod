//
//  ThemePanel.swift
//  ThawabForGod
//

import SwiftUI

/// Step ② — theme and appearance (plan §2).
///
/// Appearance and accent are applied to the onboarding itself the moment they are picked —
/// the draft theme sits at the root of the flow — and each change plays the theme ripple from the
/// control that made it. The app icon (iOS) hops onto a dock in the frame's mini Home.
struct ThemePanel: View {
    @Bindable var viewModel: OnboardingViewModel
    @Binding var ripple: ThemeRippleEvent?

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            section(.appearanceLabel) {
                HStack(spacing: AppSpacing.sm) {
                    ForEach(AppearanceOverride.allCases, id: \.self) { appearance in
                        appearanceChip(appearance)
                    }
                }
            }

            section(.accentLabel) {
                HStack(spacing: AppSpacing.lg) {
                    ForEach(AccentPalette.allCases, id: \.self) { palette in
                        accentSwatch(palette)
                    }
                }
            }

            if viewModel.supportsAppIcons {
                section(.appIconLabel) {
                    AppIconPicker(viewModel: viewModel)
                }
            }
        }
        .frame(maxWidth: 420, alignment: .leading)
    }

    private func section<Content: View>(_ label: L10nKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(l10n.string(label))
                .appFont(.subheadline, weight: .semibold)
                .foregroundStyle(theme.textPrimary)
            content()
        }
    }

    // MARK: Appearance

    private func appearanceChip(_ appearance: AppearanceOverride) -> some View {
        let isSelected = viewModel.appearance == appearance
        return Text(l10n.string(appearance.labelKey))
            .appFont(.callout, weight: isSelected ? .semibold : .regular)
            .foregroundStyle(isSelected ? theme.accent : theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(isSelected ? theme.accent.opacity(0.14) : theme.surface, in: .capsule)
            .overlay { Capsule().strokeBorder(isSelected ? theme.accent : theme.separator, lineWidth: 1) }
            .contentShape(.capsule)
            .onTapGesture(coordinateSpace: .named(onboardingCoordinateSpace)) { location in
                guard !isSelected else { return }
                ripple = ThemeRippleEvent(
                    origin: location,
                    color: rippleColor(for: appearance),
                    apply: { viewModel.select(appearance: appearance) }
                )
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { viewModel.select(appearance: appearance) }
    }

    /// The ground the new appearance will have, so the circle *is* the new screen. For "follow
    /// the system" that is whichever the system is in now.
    private func rippleColor(for appearance: AppearanceOverride) -> Color {
        let isDark = (appearance.colorScheme ?? colorScheme) == .dark
        // The surface tokens resolve per appearance, so the circle borrows the bezel's near-black
        // for dark and the palette's background for light rather than naming a colour.
        return isDark ? theme.deviceBezel : theme.surface
    }

    // MARK: Accent

    private func accentSwatch(_ palette: AccentPalette) -> some View {
        let isSelected = viewModel.accent == palette
        let colour = theme.color(of: palette)
        return Circle()
            .fill(colour)
            .frame(width: 40, height: 40)
            .overlay {
                if isSelected {
                    Image(systemName: "checkmark")
                        .appFont(.callout, weight: .bold)
                        .foregroundStyle(theme.background)
                }
            }
            .padding(3)
            .overlay { Circle().strokeBorder(isSelected ? colour : .clear, lineWidth: 2) }
            .contentShape(.circle)
            .onTapGesture(coordinateSpace: .named(onboardingCoordinateSpace)) { location in
                guard !isSelected else { return }
                ripple = ThemeRippleEvent(
                    origin: location,
                    color: colour.opacity(0.35),
                    apply: { viewModel.select(accent: palette) }
                )
            }
            .accessibilityElement()
            .accessibilityLabel(l10n.string(palette.labelKey))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { viewModel.select(accent: palette) }
    }
}

/// The four icon tiles. The chosen one also hops onto the dock in the device frame
/// (`LiveHomeMini`), which is where the reader will see it.
private struct AppIconPicker: View {
    let viewModel: OnboardingViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            ForEach(AppIconChoice.allCases) { choice in
                Button {
                    withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .bouncy(duration: 0.5, extraBounce: 0.2)) {
                        viewModel.select(appIcon: choice)
                    }
                } label: {
                    AppIconTile(choice: choice, size: 48)
                        .overlay {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(viewModel.appIcon == choice ? theme.accent : .clear, lineWidth: 2)
                                .padding(-3)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l10n.string(choice.labelKey))
                .accessibilityAddTraits(viewModel.appIcon == choice ? .isSelected : [])
            }
        }
    }
}

/// An icon's preview image, in the icon's rounded square.
struct AppIconTile: View {
    let choice: AppIconChoice
    let size: CGFloat

    var body: some View {
        Image(choice.previewAssetName, bundle: .main)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * 0.225, style: .continuous))
    }
}
