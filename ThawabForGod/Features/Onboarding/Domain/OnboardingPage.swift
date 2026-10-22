//
//  OnboardingPage.swift
//  ThawabForGod
//

import Foundation

/// The device a tour runs on, for choosing pages and screenshots. Domain's twin of the kit's
/// `OnboardingDevice`, which adds the mockups' proportions.
nonisolated enum OnboardingPlatform: String, CaseIterable, Sendable {
    case phone
    case pad
    case mac
}

/// The platforms a page appears on.
nonisolated struct OnboardingPlatforms: OptionSet, Hashable, Sendable {
    let rawValue: Int

    init(rawValue: Int) {
        self.rawValue = rawValue
    }

    static let phone = OnboardingPlatforms(rawValue: 1 << 0)
    static let pad = OnboardingPlatforms(rawValue: 1 << 1)
    static let mac = OnboardingPlatforms(rawValue: 1 << 2)

    static let iOS: OnboardingPlatforms = [.phone, .pad]
    static let all: OnboardingPlatforms = [.phone, .pad, .mac]

    init(_ platform: OnboardingPlatform) {
        switch platform {
        case .phone: self = .phone
        case .pad: self = .pad
        case .mac: self = .mac
        }
    }
}

/// The features the showcase phase tours, one page each.
nonisolated enum OnboardingFeature: String, CaseIterable, Sendable {
    case mushaf
    case quran
    case hadith
    case calendar
    case adhkar
}

/// What a page *does* — which leaf the flow draws beside the device frame, and which part of the
/// draft it can touch. The kit only ever had one kind of page; this is what lets a catalog row be
/// a question, a permission or a showcase without the flow knowing which.
nonisolated enum OnboardingPageKind: Equatable, Sendable {
    case welcome
    case languageFormat
    case theme
    case location
    /// The calculation method and madhab. A page of its own until O6 folds it into `location`,
    /// where the plan puts it; kept apart for now so today's flow survives the re-host unchanged.
    case calculationMethod
    case notifications
    /// Mac only: open Noor at login.
    case loginItem
    case feature(OnboardingFeature)
    case widgets
    case ready
}

/// A screenshot in the asset catalog's `Onboarding/` folder, by name. A string rather than an
/// `Image` so pages are Domain values; the kit resolves it.
nonisolated struct OnboardingScreenshotID: Hashable, Sendable, ExpressibleByStringLiteral {
    let name: String

    init(_ name: String) {
        self.name = name
    }

    init(stringLiteral value: String) {
        self.name = value
    }
}

/// One page of the tour: a row of `OnboardingCatalog+Noor.swift`.
nonisolated struct OnboardingPage: Identifiable, Equatable, Sendable {
    /// Stable across builds — the resume key (`SettingsKey.onboardingResumePage`) stores it, so a
    /// renamed id would send a relaunching reader back to the start.
    let id: String
    let kind: OnboardingPageKind
    /// `nil` for Welcome and Ready, which belong to no phase.
    let phase: OnboardingPhase?
    let platforms: OnboardingPlatforms
    /// The onboarding version that introduced the page. A What's New run shows the Features
    /// pages newer than the version the reader last saw.
    let since: Int
    let title: L10nKey
    let subtitle: L10nKey
    let screenshot: OnboardingScreenshotID?
    let focus: OnboardingFocus

    init(
        id: String,
        kind: OnboardingPageKind,
        phase: OnboardingPhase?,
        platforms: OnboardingPlatforms = .all,
        since: Int = 1,
        title: L10nKey,
        subtitle: L10nKey,
        screenshot: OnboardingScreenshotID? = nil,
        focus: OnboardingFocus = .none
    ) {
        self.id = id
        self.kind = kind
        self.phase = phase
        self.platforms = platforms
        self.since = since
        self.title = title
        self.subtitle = subtitle
        self.screenshot = screenshot
        self.focus = focus
    }
}
