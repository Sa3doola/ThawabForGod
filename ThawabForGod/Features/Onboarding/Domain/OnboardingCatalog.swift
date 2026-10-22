//
//  OnboardingCatalog.swift
//  ThawabForGod
//

import Foundation

/// The list of pages, per platform (plan D2). The app's one is `NoorOnboardingCatalog`, in
/// `OnboardingCatalog+Noor.swift`; tests bring their own.
nonisolated protocol OnboardingCatalog: Sendable {
    /// The onboarding version this build ships. Stored as `onboardingSeenVersion` when a run
    /// finishes; raising it shows the newer Features pages to readers who saw an older one.
    var currentVersion: Int { get }

    /// Every page this platform can show, in order.
    func allPages(for platform: OnboardingPlatform) -> [OnboardingPage]
}

nonisolated extension OnboardingCatalog {
    /// The pages one run shows.
    ///
    /// - `seenVersion` 0: the full run — every page for the platform.
    /// - Otherwise What's New: only the Features pages introduced after `seenVersion`. Settings
    ///   and permissions were answered the first time and stay answered.
    ///
    /// A page whose `platforms` leaves this platform out never appears, whatever list the catalog
    /// returned it in.
    func pages(for platform: OnboardingPlatform, seenVersion: Int) -> [OnboardingPage] {
        let pages = allPages(for: platform).filter { $0.platforms.contains(OnboardingPlatforms(platform)) }
        guard seenVersion > 0 else { return pages }
        return pages.filter { $0.phase == .features && $0.since > seenVersion }
    }

    /// What launch should do, given what the reader has seen.
    func routeDecision(platform: OnboardingPlatform, seenVersion: Int) -> OnboardingRouteDecision {
        if seenVersion <= 0 { return .full }
        guard seenVersion < currentVersion,
              !pages(for: platform, seenVersion: seenVersion).isEmpty else { return .none }
        return .whatsNew(from: seenVersion)
    }
}

/// Whether launch opens onboarding, and which kind.
nonisolated enum OnboardingRouteDecision: Equatable, Sendable {
    /// The first run.
    case full
    /// A short run of the Features pages added since `from`.
    case whatsNew(from: Int)
    /// Straight to the app.
    case none
}
