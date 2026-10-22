//
//  OnboardingDeviceFrame.swift
//  ThawabForGod
//

import SwiftUI

/// An iPhone or iPad mockup: a bezel with a hairline edge around a rounded screen. The Mac has
/// its own, `MacBookFrame`, because a laptop is a lid and a base rather than a slab.
///
/// The frame is sized by its aspect ratio and the space it is offered; the corner radius and the
/// bezel are fractions of the screen's width, so one mockup reads the same at every size.
struct OnboardingDeviceFrame<Screen: View>: View {
    let device: OnboardingDevice
    @ViewBuilder var screen: Screen

    @Environment(\.theme) private var theme
    @Environment(\.onboardingConfiguration) private var configuration

    var body: some View {
        Color.clear
            .aspectRatio(configuration.screenAspectRatio(for: device), contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    let radius = width * device.cornerRatio
                    let bezel = max(width * device.bezelRatio, 4)
                    let screenShape = RoundedRectangle(cornerRadius: radius, style: .continuous)
                    let bodyShape = RoundedRectangle(cornerRadius: radius + bezel, style: .continuous)

                    screen
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .background(theme.deviceBezel)
                        .clipShape(screenShape)
                        .padding(bezel)
                        .background(theme.deviceBezel, in: bodyShape)
                        .overlay {
                            bodyShape.strokeBorder(theme.deviceBezelEdge, lineWidth: 1.5)
                        }
                        .padding(-bezel)
                }
            }
    }
}
