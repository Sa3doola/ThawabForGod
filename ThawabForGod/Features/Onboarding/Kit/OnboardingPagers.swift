//
//  OnboardingPagers.swift
//  ThawabForGod
//

import SwiftUI

// MARK: - Screenshots

/// Every page's screenshot side by side inside the clipped screen; the active one slides in.
/// With `zoomsInside` (the iPad layout) the active screenshot zooms within the screen instead of
/// the whole device scaling.
///
/// **The slide follows the reading direction (K6).** `offset(x:)` is in absolute screen points —
/// it does not mirror — so the kit's `page - index` put the next page on the right in Arabic too,
/// sliding in against the swipe that summoned it. The sign flips under right-to-left.
struct OnboardingScreenshotPager<Page: OnboardingFlowPage>: View {
    let context: OnboardingContext<Page>
    var spacing: CGFloat = 12
    var zoomsInside = false

    @Environment(\.theme) private var theme
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let direction: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
            ZStack {
                ForEach(Array(context.pages.enumerated()), id: \.element.id) { position, page in
                    let zoom = position == context.index && zoomsInside ? context.zoom : .none

                    screen(for: page)
                        .frame(width: size.width, height: size.height)
                        .animation(context.zoomAnimation) {
                            $0.scaleEffect(zoom.scale, anchor: zoom.clampedAnchor)
                        }
                        .clipped()
                        .offset(x: CGFloat(position - context.index) * (size.width + spacing) * direction)
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func screen(for page: Page) -> some View {
        if let screenshot = page.screenshot {
            screenshot
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            theme.background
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
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(LocalizationManager.self) private var l10n

    var body: some View {
        // `visualEffect`'s offset is in absolute points too, so it flips like the screenshots'.
        let direction: CGFloat = layoutDirection == .rightToLeft ? -1 : 1
        ZStack {
            ForEach(Array(context.pages.enumerated()), id: \.element.id) { position, page in
                let isActive = position == context.index
                let slides = style == .slide && !context.reduceMotion
                let offsetFactor = slides ? CGFloat(position - context.index) * direction : 0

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
