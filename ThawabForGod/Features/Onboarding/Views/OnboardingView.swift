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

    var body: some View {
        // The view model already holds this device's pages, so every slot gets the same list.
        let pages = viewModel.pages
        OnboardingLayoutView(
            content: OnboardingContent(phone: pages, pad: pages, mac: pages),
            index: $viewModel.pageIndex,
            onFinish: { coordinator.finish($0) }
        ) { page in
            OnboardingStepPanel(page: page, viewModel: viewModel)
        }
    }
}
