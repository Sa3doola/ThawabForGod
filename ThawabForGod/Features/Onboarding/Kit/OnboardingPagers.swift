//
//  OnboardingPagers.swift
//  ThawabForGod
//

import SwiftUI

// MARK: - Screenshots

/// Every page's screenshot side by side inside the clipped screen; the active one slides in.
/// The active screenshot carries the page's spotlight. With `zoomsInside` (the iPad layout) the
/// camera also moves it within the screen; otherwise the layout moves the whole device.
///
/// **The slide already follows the reading direction (K6, checked rather than assumed).** The
/// plan expected `offset(x:)` to need its sign flipped in Arabic. It does not: SwiftUI mirrors a
/// horizontal offset under right-to-left — measured on the simulator, +100 from the leading edge
/// of a 400-point frame lands at x = 280 — so the kit's `page - index` already puts the next
/// page on the left in Arabic. Flipping it again would slide every page in against its swipe.
struct OnboardingScreenshotPager<Page: OnboardingFlowPage, Screen: View>: View {
    let context: OnboardingContext<Page>
    var spacing: CGFloat = 12
    var zoomsInside = false
    /// A live screen drawn over the page's screenshot, for pages whose frame shows the app
    /// itself rather than a picture of it (the Settings phase's mini Home).
    @ViewBuilder var screen: (Page) -> Screen

    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                ForEach(Array(context.pages.enumerated()), id: \.element.id) { position, page in
                    let shot = position == context.index ? context.shot : .whole

                    screen(for: page)
                        .frame(width: size.width, height: size.height)
                        .onboardingSpotlight(shot, reduceMotion: context.reduceMotion)
                        .onboardingCamera(
                            zoomsInside ? shot : .whole,
                            maxScale: context.configuration.maxZoomScale,
                            animation: context.zoomAnimation
                        )
                        .clipped()
                        .offset(x: CGFloat(position - context.index) * (size.width + spacing))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func screen(for page: Page) -> some View {
        ZStack {
            if let screenshot = page.screenshotImage {
                screenshot
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                theme.background
            }
            screen(page)
        }
    }
}

// MARK: - Copy

/// Stacks every page's title and subtitle so the height never jumps, and moves between them.
///
/// Titles and subtitles wrap rather than shrink: a long Arabic subtitle at a large text size gets
/// the lines it needs, and the device above gives way.
struct OnboardingTextPager<Page: OnboardingFlowPage>: View {
    enum Style {
        /// Pages slide sideways with a blur (iPhone, iPad).
        case slide
        /// Pages cross-fade in place (Mac, where the device animates instead).
        case fade
    }

    let context: OnboardingContext<Page>
    var style: Style = .slide
    var titleStyle: AppTextStyle = .title2
    var subtitleStyle: AppTextStyle = .callout
    var alignment: HorizontalAlignment = .center

    @Environment(\.theme) private var theme
    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        // `visualEffect`'s offset mirrors under right-to-left like `offset(x:)` (measured the
        // same way), so the copy slides with the screenshots without a sign of its own.
        ZStack {
            ForEach(Array(context.pages.enumerated()), id: \.element.id) { position, page in
                let isActive = position == context.index
                let slides = style == .slide && !context.reduceMotion
                let offsetFactor = slides ? CGFloat(position - context.index) : 0

                VStack(alignment: alignment, spacing: AppSpacing.sm) {
                    Text(l10n.string(page.title))
                        .appFont(titleStyle, weight: .semibold)
                        .foregroundStyle(theme.textPrimary)

                    Text(l10n.string(page.subtitle))
                        .appFont(subtitleStyle, weight: .medium)
                        .foregroundStyle(theme.textSecondary)
                }
                .multilineTextAlignment(textAlignment)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
                .visualEffect { content, proxy in
                    content.offset(x: offsetFactor * proxy.size.width)
                }
                .blur(radius: isActive || context.reduceMotion ? 0 : 20)
                .opacity(isActive ? 1 : 0)
                .accessibilityHidden(!isActive)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var textAlignment: TextAlignment {
        switch alignment {
        case .leading: .leading
        case .trailing: .trailing
        default: .center
        }
    }
}

extension OnboardingScreenshotPager where Screen == EmptyView {
    init(context: OnboardingContext<Page>, spacing: CGFloat = 12, zoomsInside: Bool = false) {
        self.init(context: context, spacing: spacing, zoomsInside: zoomsInside) { _ in EmptyView() }
    }
}
