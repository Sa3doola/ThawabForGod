//
//  OnboardingView.swift
//  ThawabForGod
//

import SwiftUI

/// The first run: the catalog's pages in the kit's layouts, each page's question under its copy.
///
/// The view model owns the page index, so the coordinator can jump or resume without reaching
/// in here; the flow reports how it ended and the coordinator hands over to Home.
/// `OnboardingContainerView`, the four-step flow this replaces, is no longer routed and goes in O8.
struct OnboardingView: View {
    @Bindable var viewModel: OnboardingViewModel
    let coordinator: OnboardingCoordinator

    @Environment(\.theme) private var appTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ripple: ThemeRippleEvent?

    var body: some View {
        // The view model already holds this device's pages, so every slot gets the same list.
        let pages = viewModel.pages
        OnboardingLayoutView(
            content: OnboardingContent(phone: pages, pad: pages, mac: pages),
            index: $viewModel.pageIndex,
            onFinish: { coordinator.finish($0) },
            accessory: { page in
                OnboardingStepPanel(page: page, viewModel: viewModel, coordinator: coordinator, ripple: $ripple)
            },
            screen: { page in
                // The Settings phase draws the app itself in the frame, in the draft's choices.
                if page.kind == .languageFormat || page.kind == .theme, let preview = viewModel.preview {
                    LiveHomeMini(
                        environment: preview,
                        device: .current,
                        dockIcon: page.kind == .theme && viewModel.supportsAppIcons ? viewModel.appIcon : nil
                    )
                }
            }
        )
        // The draft theme at the root of the flow (O4.3): an accent or appearance picked here
        // repaints the onboarding at once, though nothing is stored until Ready.
        .environment(\.theme, viewModel.preview?.theme.theme ?? appTheme)
        .tint(viewModel.preview?.theme.theme.accent ?? appTheme.accent)
        .preferredColorScheme(viewModel.preview?.theme.appearance.colorScheme)
        .themeRipple($ripple, reduceMotion: reduceMotion)
    }
}
