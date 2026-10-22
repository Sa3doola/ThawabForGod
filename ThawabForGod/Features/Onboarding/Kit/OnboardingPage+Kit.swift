//
//  OnboardingPage+Kit.swift
//  ThawabForGod
//

import SwiftUI

/// The catalog's pages, drawn by the kit. The one place a page's screenshot name becomes an
/// `Image`, so Domain never sees one.
extension OnboardingPage: OnboardingFlowPage {
    var screenshotImage: Image? {
        screenshot.map { Image("Onboarding/\($0.name)", bundle: .main) }
    }
}
