//
//  OnboardingLayout+Platform.swift
//  ThawabForGod
//

import SwiftUI

/// Picks the layout for the space the flow has, and the pages for the device it runs on (K5).
///
/// **Layout by width, content by device.** The kit asked the idiom for both. Here the
/// size class chooses the arrangement — the phone layout at compact width, the iPad's at regular
/// — and `OnboardingDevice.current` chooses which screenshots, so an iPad in Slide Over gets the
/// phone layout with iPad screenshots in an iPad mockup, and rotating an iPhone Pro Max into a
/// regular width gives it the side-by-side arrangement with its own screens.
///
/// The Mac has no size classes and always draws the MacBook card. Width is otherwise not spelled
/// `#if` in this app; this file is the exception because `horizontalSizeClass` does not exist on
/// macOS at all.
struct OnboardingLayoutView<Page: OnboardingFlowPage>: View {
    let content: OnboardingContent<Page>
    @Binding var index: Int
    let onFinish: (OnboardingResult) -> Void

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        let device = OnboardingDevice.current
        let pages = content.pages(for: device)
        #if os(iOS)
        if horizontalSizeClass == .regular {
            OnboardingPadLayout(pages: pages, device: device, index: $index, onFinish: onFinish)
        } else {
            OnboardingPhoneLayout(pages: pages, device: device, index: $index, onFinish: onFinish)
        }
        #else
        OnboardingMacLayout(pages: pages, index: $index, onFinish: onFinish)
        #endif
    }
}
