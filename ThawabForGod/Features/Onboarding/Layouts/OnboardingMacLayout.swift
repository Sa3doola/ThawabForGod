//
//  OnboardingMacLayout.swift
//  ThawabForGod
//

import SwiftUI

/// The Mac layout: a MacBook that zooms toward each feature, in a rounded card with the copy
/// beneath it. Drawn as a view here; the floating, borderless window that will host it for the
/// Features phase is O7's (plan D6, K7), declared in `ThawabForGodApp` rather than here.
struct OnboardingMacLayout<Page: OnboardingFlowPage, Accessory: View, Screen: View>: View {
    let pages: [Page]
    @Binding var index: Int
    let onFinish: (OnboardingResult) -> Void
    /// What the page asks, under its copy: the location buttons, the method pickers. Empty for a
    /// page that only shows.
    @ViewBuilder let accessory: (Page) -> Accessory
    /// A live screen in the device frame for this page, over its screenshot.
    @ViewBuilder let screen: (Page) -> Screen

    @Environment(\.theme) private var theme

    private let cornerRadius: CGFloat = 30

    var body: some View {
        OnboardingFlow(pages: pages, index: $index, onFinish: onFinish) { context in
            VStack(spacing: 0) {
                // The camera goes on the MacBook itself, before the frame and padding: its
                // rectangles are in the screen's units, so the view it moves must be the screen.
                macBook(context)
                    .compositingGroup()
                    .onboardingCamera(context)
                    .frame(height: 290)
                    .padding(.top, 48)

                VStack(spacing: 20) {
                    OnboardingTextPager(
                        context: context,
                        style: .fade,
                        titleStyle: .largeTitle,
                        subtitleStyle: .title3
                    )
                    .onboardingBlurPulse(trigger: context.index, radius: 15, isEnabled: !context.reduceMotion)

                    accessory(context.page)

                    // Below the copy rather than above it: the top of this panel is where the
                    // zoomed MacBook fades out, and a rail drawn there sits on the screenshot.
                    if !context.phaseProgress.isEmpty {
                        OnboardingPhaseRail(context: context)
                            .frame(maxWidth: 360)
                    }

                    OnboardingPageIndicator(count: context.pages.count, index: context.index)

                    OnboardingPrimaryButton(context: context, maxWidth: 300)
                        .padding(.top, AppSpacing.xs)
                }
                .padding(.top, 44)
                .padding(.horizontal, 48)
                .padding(.bottom, AppSpacing.xxl)
                .background { fadingBackground }
            }
            .overlay(alignment: .top) {
                OnboardingTopBar(context: context)
                    .controlSize(.small)
                    .padding(14)
            }
            .frame(width: 600)
            .clipShape(.rect(cornerRadius: cornerRadius))
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(theme.background)
                    .strokeBorder(theme.separator, lineWidth: 1)
            }
        }
    }

    private func macBook(_ context: OnboardingContext<Page>) -> some View {
        MacBookFrame {
            // Every screenshot cross-fades in place, so the swap happens under the blur rather
            // than before it.
            ZStack {
                ForEach(Array(context.pages.enumerated()), id: \.element.id) { position, page in
                    let isActive = position == context.index
                    ZStack {
                        page.screenshotImage?
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                        screen(page)
                    }
                    .onboardingSpotlight(isActive ? context.shot : .whole, reduceMotion: context.reduceMotion)
                    .opacity(isActive ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .onboardingBlurPulse(trigger: context.index, radius: 25, isEnabled: !context.reduceMotion)
            .accessibilityHidden(true)
        }
    }

    /// Covers the zoomed MacBook behind the copy.
    private var fadingBackground: some View {
        Rectangle()
            .fill(theme.background)
            .mask(FadeMask(edge: .top, fadeFraction: 0.4))
            .padding(.top, -30)
            .padding(.bottom, -50)
    }
}

// MARK: - Previews

#if DEBUG
private func macPreview(_ variant: OnboardingPreviewVariant) -> some View {
    OnboardingPreviewHost(variant) { index in
        OnboardingMacLayout(pages: OnboardingContent.preview.mac, index: index, onFinish: { _ in })
            .padding(40)
    }
}

#Preview("Mac · English", traits: .sizeThatFitsLayout) { macPreview(.english) }
#Preview("Mac · English dark", traits: .sizeThatFitsLayout) { macPreview(.englishDark) }
#Preview("Mac · Arabic", traits: .sizeThatFitsLayout) { macPreview(.arabic) }
#Preview("Mac · Arabic dark", traits: .sizeThatFitsLayout) { macPreview(.arabicDark) }
#Preview("Mac · Reduce Motion", traits: .sizeThatFitsLayout) { macPreview(.reducedMotion) }
#endif
