//
//  HomeCardButtonStyle.swift
//  ThawabForGod
//

import SwiftUI

/// The press feedback for a tappable card on Home: it gives a little under the finger.
///
/// `.plain` gave none, so a card that pushes a screen looked exactly like one that does not
/// (redesign P4). This scales the card to 98 % on press-in over about 120 ms, ease-out — the same
/// beat `AppHover` uses for the pointer — and springs back on release.
///
/// **Under Reduce Motion it dims instead of scaling.** A scale is motion; an opacity change is
/// not, and the reader still needs to see that the press landed.
struct HomeCardButtonStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        HomeCardPressedLabel(configuration: configuration)
    }

    // MARK: The rule, as numbers

    /// The scale a card is drawn at. `1` unless pressed with motion allowed.
    nonisolated static func scale(isPressed: Bool, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? 0.98 : 1
    }

    /// The opacity a card is drawn at. `1` unless pressed under Reduce Motion.
    nonisolated static func opacity(isPressed: Bool, reduceMotion: Bool) -> Double {
        isPressed && reduceMotion ? 0.7 : 1
    }

    /// Press-in and release take the same short ease-out, so a quick tap still shows both halves.
    static let animation: Animation = .easeOut(duration: 0.12)
}

extension ButtonStyle where Self == HomeCardButtonStyle {
    /// A card on Home that does something when tapped.
    static var homeCard: HomeCardButtonStyle { HomeCardButtonStyle() }
}

/// A view rather than the style's own body, so it can read `\.accessibilityReduceMotion`.
private struct HomeCardPressedLabel: View {
    let configuration: ButtonStyle.Configuration

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .scaleEffect(
                HomeCardButtonStyle.scale(isPressed: configuration.isPressed, reduceMotion: reduceMotion)
            )
            .opacity(
                HomeCardButtonStyle.opacity(isPressed: configuration.isPressed, reduceMotion: reduceMotion)
            )
            .animation(HomeCardButtonStyle.animation, value: configuration.isPressed)
    }
}

#if DEBUG
/// A button that is always drawn pressed, so the canvas can show the pressed state without a
/// finger on it.
private struct PressedPreview: View {
    let reduceMotion: Bool

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: AppSpacing.lg) {
            sample(isPressed: false)
            sample(isPressed: true)
        }
        .padding(AppSpacing.lg)
        .background(theme.background)
    }

    private func sample(isPressed: Bool) -> some View {
        Text(verbatim: isPressed ? "Pressed" : "At rest")
            .appFont(.headline)
            .foregroundStyle(theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(AppSpacing.xl)
            .appCard()
            .scaleEffect(HomeCardButtonStyle.scale(isPressed: isPressed, reduceMotion: reduceMotion))
            .opacity(HomeCardButtonStyle.opacity(isPressed: isPressed, reduceMotion: reduceMotion))
    }
}

#Preview("Pressed: scale", traits: .fixedLayout(width: 390, height: 160)) {
    PressedPreview(reduceMotion: false)
}

#Preview("Pressed: Reduce Motion dims", traits: .fixedLayout(width: 390, height: 160)) {
    // `\.accessibilityReduceMotion` is read-only, so the rule is fed the flag directly; the
    // live path reads the same rule from the environment.
    PressedPreview(reduceMotion: true)
}
#endif
