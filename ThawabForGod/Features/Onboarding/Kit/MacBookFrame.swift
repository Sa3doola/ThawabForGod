//
//  MacBookFrame.swift
//  ThawabForGod
//

import SwiftUI

/// A MacBook mockup: the screen in an aluminium lid, the camera notch, and the base below it.
///
/// The kit drew the screen with `ConcentricRectangle`, which is iOS and macOS 26 (K1). The lid
/// is a fixed shape, so an `UnevenRoundedRectangle` with the same top radius draws the same thing
/// on every OS this app supports.
struct MacBookFrame<Screen: View>: View {
    @ViewBuilder var screen: Screen

    @Environment(\.theme) private var theme
    @Environment(\.onboardingConfiguration) private var configuration

    private let screenShape = UnevenRoundedRectangle(
        topLeadingRadius: 5,
        topTrailingRadius: 5,
        style: .continuous
    )

    var body: some View {
        ZStack {
            screenShape.fill(theme.deviceBezel)

            screen
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(screenShape)

            bezel
        }
        .aspectRatio(configuration.screenAspectRatio(for: .mac), contentMode: .fit)
    }

    private var bezel: some View {
        ZStack(alignment: .top) {
            screenShape
                .stroke(theme.macAluminum, lineWidth: 3)

            // The camera notch.
            bottomRounded(3)
                .fill(theme.deviceBezel)
                .frame(width: 50, height: 8)
                .offset(y: 3.5)

            // The base, wider than the lid, with the thumb notch in its front edge.
            bottomRounded(5)
                .fill(theme.macAluminum)
                .overlay(alignment: .top) {
                    bottomRounded(2)
                        .fill(theme.deviceBezel.opacity(0.3))
                        .frame(width: 80, height: 3)
                }
                .frame(height: 10)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, -35)
                .offset(y: 9)
        }
        .padding(-3)
        .accessibilityHidden(true)
    }

    private func bottomRounded(_ radius: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .continuous)
    }
}
