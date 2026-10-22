//
//  LiveHomeMini.swift
//  ThawabForGod
//

import SwiftUI

/// The Settings phase's screen: the real Home header and next-prayer card, drawn in the draft's
/// theme, digits and hour cycle, so every choice changes something the reader can see (plan §2).
///
/// Laid out at the device's own point size and scaled into the frame, so it looks exactly like the
/// screenshot pages around it. Times and the Hijri date roll when the digits or the clock change
/// (`.numericText()`). Read-only: nothing in it is tappable.
struct LiveHomeMini: View {
    let environment: OnboardingPreviewEnvironment
    let device: OnboardingDevice
    /// The icon to show on a dock at the foot of the screen — the theme step's icon choice, seen
    /// where the reader will see it. `nil` draws no dock.
    var dockIcon: AppIconChoice?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(\.colorScheme) private var inheritedScheme
    @Environment(\.layoutDirection) private var inheritedDirection

    var body: some View {
        GeometryReader { proxy in
            let design = device.designSize
            let scale = proxy.size.width / design.width
            content
                .frame(width: design.width, height: design.height, alignment: .top)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var content: some View {
        let theme = environment.theme.theme
        return VStack(alignment: .leading, spacing: AppSpacing.lg) {
            HomeHeader(viewModel: environment.home)
            if case .ready(let state) = environment.home.phase {
                NextPrayerCard(viewModel: environment.home, state: state, open: {})
            }
            Spacer(minLength: 0)
            if let dockIcon {
                dock(dockIcon)
            }
        }
        .padding(.horizontal, AppSpacing.xl)
        .padding(.bottom, AppSpacing.xl)
        .padding(.top, device == .mac ? AppSpacing.xxl : 64)
        .frame(maxWidth: device == .mac ? 720 : .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(theme.background)
        // The draft's palette and appearance, set here rather than through `.themed(_:)`, whose
        // `preferredColorScheme` would reach past the frame and repaint the whole window.
        .environment(\.theme, theme)
        .environment(\.colorScheme, environment.theme.appearance.colorScheme ?? inheritedScheme)
        .tint(theme.accent)
        .environment(environment.localization)
        .environment(\.layoutDirection, environment.previewDirection ?? inheritedDirection)
        .contentTransition(.numericText())
    }
}

extension LiveHomeMini {
    /// A Home Screen dock with the chosen icon on it; a new choice drops in from above.
    fileprivate func dock(_ icon: AppIconChoice) -> some View {
        HStack {
            AppIconTile(choice: icon, size: 64)
                .id(icon)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .offset(y: -80).combined(with: .scale(scale: 0.5)).combined(with: .opacity),
                    removal: .opacity
                ))
        }
        .frame(maxWidth: .infinity, minHeight: 92)
        .background(environment.theme.theme.surface.opacity(0.85), in: .rect(cornerRadius: 32, style: .continuous))
    }
}

extension OnboardingDevice {
    /// The point size the live screens are laid out at before being scaled into the frame —
    /// the size of the screenshots beside them.
    var designSize: CGSize {
        switch self {
        case .phone: CGSize(width: 402, height: 874)
        case .pad: CGSize(width: 1032, height: 1376)
        case .mac: CGSize(width: 1512, height: 977)
        }
    }
}
