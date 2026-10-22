//
//  OnboardingPhaseTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

struct OnboardingPhaseTests {

    /// Welcome, two Settings pages, one Permissions page, three Features pages, Ready.
    private let phases: [OnboardingPhase?] = [
        nil, .settings, .settings, .permissions, .features, .features, .features, nil,
    ]

    @Test func everyPhaseIsEmptyOnWelcome() {
        let progress = OnboardingPhase.progress(phases: phases, at: 0)
        #expect(progress == [.settings: 0, .permissions: 0, .features: 0])
    }

    @Test func aPhaseFillsAStepAtATime() {
        let progress = OnboardingPhase.progress(phases: phases, at: 1)
        #expect(progress[.settings] == 0.5)
        #expect(progress[.permissions] == 0)
    }

    @Test func aPhaseIsFullOnItsLastPageAndStaysFull() {
        #expect(OnboardingPhase.progress(phases: phases, at: 2)[.settings] == 1)
        #expect(OnboardingPhase.progress(phases: phases, at: 5)[.settings] == 1)
        #expect(OnboardingPhase.progress(phases: phases, at: 5)[.features] == 2.0 / 3.0)
    }

    @Test func everyPhaseIsFullOnReady() {
        let progress = OnboardingPhase.progress(phases: phases, at: 7)
        #expect(progress == [.settings: 1, .permissions: 1, .features: 1])
    }

    /// A What's New run has only Features pages; the other two are not drawn.
    @Test func aPhaseWithNoPagesIsLeftOut() {
        let progress = OnboardingPhase.progress(phases: [.features, .features, nil], at: 0)
        #expect(progress == [.features: 0.5])
    }

    @Test func noPhasesMeansNoRail() {
        #expect(OnboardingPhase.progress(phases: [nil, nil], at: 1).isEmpty)
    }
}
