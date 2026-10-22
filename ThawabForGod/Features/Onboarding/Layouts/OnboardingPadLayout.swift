//
//  OnboardingPadLayout.swift
//  ThawabForGod
//

import SwiftUI

/// The regular-width layout. Landscape puts the device and the copy side by side; portrait
/// stacks them. The zoom happens *inside* the screen, so it never runs into the copy, and a
/// blurred copy of the active screenshot tints the background.
///
/// Regular width, not "iPad": an iPhone Pro Max in landscape lands here too, with its own
/// screenshots in a phone mockup.
struct OnboardingPadLayout<Page: OnboardingFlowPage, Accessory: View, Screen: View>: View {
    let pages: [Page]
    let device: OnboardingDevice
    @Binding var index: Int
    let onFinish: (OnboardingResult) -> Void
    /// What the page asks, under its copy: the location buttons, the method pickers. Empty for a
    /// page that only shows.
    @ViewBuilder let accessory: (Page) -> Accessory
    /// A live screen in the device frame for this page, over its screenshot.
    @ViewBuilder let screen: (Page) -> Screen

    @Environment(\.theme) private var theme

    var body: some View {
        OnboardingFlow(pages: pages, index: $index, onFinish: onFinish) { context in
            GeometryReader { proxy in
                let isLandscape = proxy.size.width > proxy.size.height * 1.1

                Group {
                    if isLandscape {
                        landscape(context, size: proxy.size)
                    } else {
                        portrait(context)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .overlay(alignment: .top) {
                // Back sits beside Continue here: easier to reach, and the top-leading corner
                // belongs to the window controls when the app runs in a window.
                OnboardingTopBar(context: context, showsBackButton: false)
                    .padding(.horizontal, AppSpacing.xl)
                    .padding(.top, AppSpacing.lg)
            }
            .background { backdrop(context) }
        }
    }

    // MARK: Arrangements

    private func landscape(_ context: OnboardingContext<Page>, size: CGSize) -> some View {
        HStack(spacing: 56) {
            deviceMockup(context)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 28) {
                if !context.phaseProgress.isEmpty {
                    OnboardingPhaseRail(context: context)
                }
                OnboardingTextPager(
                    context: context,
                    titleStyle: .largeTitle,
                    subtitleStyle: .title3,
                    alignment: .leading
                )
                accessory(context.page)
                OnboardingPageIndicator(count: context.pages.count, index: context.index)
                controls(context, maxWidth: 340)
            }
            .frame(width: min(size.width * 0.34, 420))
        }
        .padding(.horizontal, 56)
        .padding(.vertical, 80)
    }

    private func portrait(_ context: OnboardingContext<Page>) -> some View {
        VStack(spacing: 40) {
            // The device takes whatever height the copy leaves and aspect-fits inside it.
            deviceMockup(context)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 20) {
                if !context.phaseProgress.isEmpty {
                    OnboardingPhaseRail(context: context)
                        .frame(maxWidth: 380)
                }
                OnboardingTextPager(context: context, titleStyle: .largeTitle, subtitleStyle: .title3)
                accessory(context.page)
                OnboardingPageIndicator(count: context.pages.count, index: context.index)
                controls(context, maxWidth: 380)
            }
            .frame(maxWidth: 560)
        }
        .padding(.horizontal, 56)
        .padding(.top, 96)
        .padding(.bottom, 48)
    }

    // MARK: Pieces

    private func controls(_ context: OnboardingContext<Page>, maxWidth: CGFloat) -> some View {
        HStack(spacing: AppSpacing.md) {
            if context.showsBackButton {
                OnboardingBackButton(context: context)
                    .controlSize(.large)
                    .transition(.opacity.combined(with: .scale(0.8)))
            }
            OnboardingPrimaryButton(context: context, maxWidth: maxWidth)
        }
        .frame(maxWidth: maxWidth + 60)
        .animation(context.animation, value: context.showsBackButton)
    }

    private func deviceMockup(_ context: OnboardingContext<Page>) -> some View {
        OnboardingDeviceFrame(device: device) {
            OnboardingScreenshotPager(context: context, spacing: AppSpacing.xl, zoomsInside: true, screen: screen)
        }
        .appElevation(.popover)
    }

    private func backdrop(_ context: OnboardingContext<Page>) -> some View {
        ZStack {
            Rectangle().fill(theme.background)

            ForEach(Array(context.pages.enumerated()), id: \.element.id) { position, page in
                page.screenshotImage?
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .blur(radius: 80)
                    .opacity(position == context.index ? 0.35 : 0)
            }
        }
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Previews

#if DEBUG
private func padPreview(_ variant: OnboardingPreviewVariant) -> some View {
    OnboardingPreviewHost(variant) { index in
        OnboardingPadLayout(
            pages: OnboardingContent.preview.pad,
            device: .pad,
            index: index,
            onFinish: { _ in }
        )
    }
}

#Preview("iPad landscape · English", traits: .fixedLayout(width: 1376, height: 1032)) { padPreview(.english) }
#Preview("iPad landscape · English dark", traits: .fixedLayout(width: 1376, height: 1032)) { padPreview(.englishDark) }
#Preview("iPad landscape · Arabic", traits: .fixedLayout(width: 1376, height: 1032)) { padPreview(.arabic) }
#Preview("iPad landscape · Arabic dark", traits: .fixedLayout(width: 1376, height: 1032)) { padPreview(.arabicDark) }
#Preview("iPad portrait · English", traits: .fixedLayout(width: 1032, height: 1376)) { padPreview(.english) }
#Preview("iPad portrait · Arabic dark", traits: .fixedLayout(width: 1032, height: 1376)) { padPreview(.arabicDark) }
#Preview("iPad · Reduce Motion", traits: .fixedLayout(width: 1376, height: 1032)) { padPreview(.reducedMotion) }
#endif
