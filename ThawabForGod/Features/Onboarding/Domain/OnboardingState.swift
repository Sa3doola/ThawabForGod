//
//  OnboardingState.swift
//  ThawabForGod
//

import Foundation

/// How a permission request ended.
///
/// `skipped` is kept apart from `denied` on purpose: a user who stepped past the screen has
/// not refused anything, and a later prompt from Settings is fair. One who said no has.
nonisolated enum PermissionOutcome: Sendable, Equatable {
    case notRequested
    case granted
    case denied
    case skipped
}

/// Everything the first run has gathered so far.
///
/// A plain value: the view model owns one and replaces it as the user moves, which makes the
/// step machine trivial to assert against in a test.
nonisolated struct OnboardingState: Equatable, Sendable {
    var step: OnboardingStep = .welcome
    var location: PermissionOutcome = .notRequested
    var notifications: PermissionOutcome = .notRequested

    /// The choices made so far, and which were made (plan D5).
    var draft = OnboardingDraft()

    /// The page on screen, by its catalog id — what a relaunch resumes on (plan D4).
    var pageID: String?

    /// The method a reader who picks none gets: the one most common in their region.
    var recommendedMethod: PrayerCalculationMethod = CalculationConfig.default.method

    init(
        step: OnboardingStep = .welcome,
        config: CalculationConfig? = nil,
        coordinates: Coordinates? = nil
    ) {
        self.step = step
        if let config {
            recommendedMethod = config.method
            if config.madhab != CalculationConfig.default.madhab { draft.set(madhab: config.madhab) }
        }
        if let coordinates { draft.set(coordinates: coordinates) }
    }

    /// The calculation the app will use: what the reader picked, or the region's recommendation.
    /// Read and written through the draft, so a pick is recorded as touched.
    var config: CalculationConfig {
        get {
            CalculationConfig(
                method: draft.method ?? recommendedMethod,
                madhab: draft.madhab ?? CalculationConfig.default.madhab
            )
        }
        set {
            if newValue.method != config.method { draft.set(method: newValue.method) }
            if newValue.madhab != config.madhab { draft.set(madhab: newValue.madhab) }
        }
    }

    /// Where the user is, once it is known — from the device if permission was granted, a city,
    /// or typed in by hand.
    var coordinates: Coordinates? {
        get { draft.coordinates }
        set { if let newValue { draft.set(coordinates: newValue) } }
    }

    /// Whether the app has a usable position by any route.
    var hasLocation: Bool { coordinates != nil }
}

/// What onboarding hands to the rest of the app when it finishes.
/// What the first run actually asked the user, and nothing else.
///
/// Language, digits, accent and appearance are deliberately absent. Onboarding never asks
/// about them, so writing them would record a preference the user never expressed — and a
/// recorded preference outranks the system for good. That is what made a user who set this app
/// to Arabic in iOS Settings keep seeing English: the language they never chose had been
/// pinned at first launch and there is no Settings screen yet to unpin it. Leaving these unset
/// lets `LocalizationManager` and `ThemeManager` fall back to the device each launch, which is
/// what a user who has expressed nothing should get. (The redesigned onboarding does ask about
/// digits, accent and appearance; those travel in `OnboardingDraft` and are written only when
/// touched — see `CompleteOnboardingUseCase`.)
nonisolated struct OnboardingSeed: Equatable, Sendable {
    let config: CalculationConfig
    let coordinates: Coordinates?
}
