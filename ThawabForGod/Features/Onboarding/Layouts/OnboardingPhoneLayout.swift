//
//  OnboardingPhoneLayout.swift
//  ThawabForGod
//

import SwiftUI

/// The compact-width layout: a device mockup that zooms toward each feature, with the rail, the
/// copy and the controls on a fading panel at the bottom.
///
/// Compact width, not "iPhone": an iPad in Slide Over lands here too, drawing an iPad mockup
/// with the iPad's screenshots — `device` is whatever the content was captured on.
struct OnboardingPhoneLayout<Page: OnboardingFlowPage, Accessory: View, Screen: View>: View {
    let pages: [Page]
    let device: OnboardingDevice
    @Binding var index: Int
    let onFinish: (OnboardingResult) -> Void
    /// What the page asks, under its copy: the location buttons, the method pickers. Empty for a
    /// page that only shows.
    @ViewBuilder let accessory: (Page) -> Accessory
    /// A live screen in the device frame for this page, over its screenshot.
    @ViewBuilder let screen: (Page) -> Screen

    /// The panel's measured height, so the device stops above it. A first guess until the
    /// panel has been laid out once.
    @State private var panelHeight: CGFloat = 220

    @Environment(\.theme) private var theme

    var body: some View {
        OnboardingFlow(pages: pages, index: $index, onFinish: onFinish) { context in
            GeometryReader { proxy in
                ZStack(alignment: .bottom) {
                    deviceMockup(context)
                        .padding(.top, 64)
                        .padding(.horizontal, 36)
                        .padding(.bottom, panelHeight + AppSpacing.sm)

                    // The copy and the page's question may take a little over half the height;
                    // past that they scroll, so the device, the dots and Continue always keep
                    // their place — at an accessibility text size the copy alone can fill a phone.
                    bottomPanel(context, maxCopyHeight: proxy.size.height * 0.55)
                }
            }
            .overlay(alignment: .top) {
                OnboardingTopBar(context: context)
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.top, AppSpacing.sm)
            }
            .background(theme.background)
        }
    }

    private func deviceMockup(_ context: OnboardingContext<Page>) -> some View {
        OnboardingDeviceFrame(device: device) {
            OnboardingScreenshotPager(context: context, screen: screen)
        }
        .compositingGroup()
        .appElevation(.popover)
        .onboardingCamera(context)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func copy(_ context: OnboardingContext<Page>) -> some View {
        VStack(spacing: AppSpacing.lg) {
            if !context.phaseProgress.isEmpty {
                OnboardingPhaseRail(context: context)
                    .padding(.horizontal, AppSpacing.sm)
            }
            OnboardingTextPager(context: context)
            accessory(context.page)
        }
    }

    private func bottomPanel(_ context: OnboardingContext<Page>, maxCopyHeight: CGFloat) -> some View {
        VStack(spacing: AppSpacing.lg) {
            ViewThatFits(in: .vertical) {
                copy(context)
                ScrollView {
                    copy(context)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .frame(maxHeight: maxCopyHeight)
            OnboardingPageIndicator(count: context.pages.count, index: context.index)
            OnboardingPrimaryButton(context: context)
                .padding(.horizontal, 14)
        }
        .padding(.horizontal, 20)
        .padding(.top, AppSpacing.lg)
        .padding(.bottom, AppSpacing.sm)
        .onboardingMeasuredHeight($panelHeight)
        .background {
            // Fades the zoomed device out behind the copy, so the text stays readable in both
            // appearances.
            VStack(spacing: 0) {
                Rectangle()
                    .fill(theme.background)
                    .fadeMask(.top, fadeFraction: 1)
                    .frame(height: 56)
                Rectangle().fill(theme.background)
            }
            .padding(.top, -56)
            .ignoresSafeArea()
        }
    }
}

// MARK: - Previews

#if DEBUG
private func phonePreview(_ variant: OnboardingPreviewVariant) -> some View {
    OnboardingPreviewHost(variant) { index in
        OnboardingPhoneLayout(
            pages: OnboardingContent.preview.phone,
            device: .phone,
            index: index,
            onFinish: { _ in }
        )
    }
}

#Preview("iPhone · English", traits: .fixedLayout(width: 402, height: 874)) { phonePreview(.english) }
#Preview("iPhone · English dark", traits: .fixedLayout(width: 402, height: 874)) { phonePreview(.englishDark) }
#Preview("iPhone · Arabic", traits: .fixedLayout(width: 402, height: 874)) { phonePreview(.arabic) }
#Preview("iPhone · Arabic dark", traits: .fixedLayout(width: 402, height: 874)) { phonePreview(.arabicDark) }
#Preview("iPhone · Reduce Motion", traits: .fixedLayout(width: 402, height: 874)) { phonePreview(.reducedMotion) }

/// An iPad in Slide Over: the phone arrangement, the iPad's screenshots (K5).
#Preview("iPad in Slide Over", traits: .fixedLayout(width: 375, height: 1024)) {
    OnboardingPreviewHost(.english) { index in
        OnboardingPhoneLayout(pages: OnboardingContent.preview.pad, device: .pad, index: index, onFinish: { _ in })
    }
}
#endif
