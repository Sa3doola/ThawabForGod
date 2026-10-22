//
//  OnboardingPhase.swift
//  ThawabForGod
//

import Foundation

/// The three parts of the first run, in the order they come (plan D1). The Welcome and Ready
/// pages belong to none of them.
nonisolated enum OnboardingPhase: String, CaseIterable, Sendable {
    case settings
    case permissions
    case features

    var titleKey: L10nKey {
        switch self {
        case .settings: .onboardingPhaseSettings
        case .permissions: .onboardingPhasePermissions
        case .features: .onboardingPhaseFeatures
        }
    }

    /// How far through each phase a reader is, from 0 to 1, given the phase of every page in
    /// order and the index of the page on screen.
    ///
    /// A phase counts the pages of its own that are at or before the current one, so it fills a
    /// step at a time and is full once its last page has been reached. That one rule covers the
    /// pages outside every phase too: on Welcome all three are empty, on Ready all three full.
    /// A phase with no pages in the list (a What's New run is Features only) is left out of the
    /// result, so the rail does not draw a segment that can never fill.
    static func progress(phases: [OnboardingPhase?], at index: Int) -> [OnboardingPhase: Double] {
        var progress: [OnboardingPhase: Double] = [:]
        for phase in allCases {
            let positions = phases.indices.filter { phases[$0] == phase }
            guard !positions.isEmpty else { continue }
            let reached = positions.filter { $0 <= index }.count
            progress[phase] = Double(reached) / Double(positions.count)
        }
        return progress
    }
}
