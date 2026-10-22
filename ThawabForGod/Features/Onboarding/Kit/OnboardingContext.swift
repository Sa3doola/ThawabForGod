//
//  OnboardingContext.swift
//  ThawabForGod
//

import SwiftUI

/// What the kit needs to know about a page. The flow is generic over it, so the kit never learns
/// which pages Noor has — that is the catalog's business (O3), and the previews bring their own.
///
/// The copy is an `L10nKey` rather than a string, so a page cannot carry text the String
/// Catalog's both-languages test has not seen.
protocol OnboardingFlowPage: Identifiable {
    var title: L10nKey { get }
    var subtitle: L10nKey { get }
    /// `nil` when the device frame has nothing to show for this page; the frame draws its empty
    /// screen rather than a placeholder image.
    var screenshot: Image? { get }
    var zoom: OnboardingZoom { get }
    /// Which segment of the phase rail this page fills. `nil` for Welcome and Ready.
    var phase: OnboardingPhase? { get }
}

/// How the device mockup zooms in on a page. Replaced by the camera's `OnboardingFocus` in O2.
///
/// `anchor` is in unit coordinates of the screen. Values slightly outside 0...1 are allowed on
/// iPhone and Mac, where the whole device scales, to push it away from the window's edge; the
/// iPad zooms *inside* the screen and clamps.
nonisolated struct OnboardingZoom: Equatable, Sendable {
    var scale: CGFloat
    var anchor: UnitPoint

    init(scale: CGFloat, anchor: UnitPoint = .center) {
        self.scale = max(scale, 1)
        self.anchor = anchor
    }

    static let none = OnboardingZoom(scale: 1)

    var clampedAnchor: UnitPoint {
        UnitPoint(x: min(max(anchor.x, 0), 1), y: min(max(anchor.y, 0), 1))
    }
}

/// How a flow ended.
nonisolated enum OnboardingResult: Equatable, Sendable {
    /// The user reached the last page and tapped the primary button.
    case completed
    /// The user tapped Skip while on `pageIndex`.
    case skipped(pageIndex: Int)
    /// The user closed the flow from the first page (only when `allowsDismiss` is on).
    case dismissed
}

/// Everything a layout needs to draw the current state and drive navigation. Built fresh by
/// `OnboardingFlow` on every render; a layout reads it and never stores it.
struct OnboardingContext<Page: OnboardingFlowPage> {
    let pages: [Page]
    let index: Int
    let animation: Animation
    let zoomAnimation: Animation
    let reduceMotion: Bool
    let configuration: OnboardingConfiguration

    let advance: () -> Void
    let goBack: () -> Void
    let skip: () -> Void

    var page: Page { pages[index] }
    var isFirst: Bool { index == 0 }
    var isLast: Bool { index == pages.count - 1 }
    /// On the first page Back becomes Close, which only exists when dismissing is allowed.
    var showsBackButton: Bool { !isFirst || configuration.allowsDismiss }
    var showsSkipButton: Bool { configuration.allowsSkip && !isLast }
    /// The zoom is decorative, so Reduce Motion drops it.
    var zoom: OnboardingZoom { reduceMotion ? .none : page.zoom }
    /// How full each phase's segment of the rail is. Empty when no page names a phase.
    var phaseProgress: [OnboardingPhase: Double] {
        OnboardingPhase.progress(phases: pages.map(\.phase), at: index)
    }
}
