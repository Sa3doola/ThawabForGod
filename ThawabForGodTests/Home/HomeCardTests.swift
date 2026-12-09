//
//  HomeCardTests.swift
//  ThawabForGodTests
//

import CoreGraphics // CGFloat; MEMBER_IMPORT_VISIBILITY means it is not re-exported
import SwiftUI // HomeCard is generic over a View; `EmptyView` fills the parameter
import Testing
@testable import ThawabForGod

/// The rules Home's card chrome is made of: how far a card's content sits from its edge at each
/// width class, what it is drawn on, and what a press does to it.
struct HomeCardTests {

    // MARK: Padding

    @Test func aPhoneCardKeepsTheSmallerPadding() {
        #expect(HomeCard<EmptyView>.padding(for: .compact) == AppSpacing.lg)
    }

    @Test(arguments: [HomeWidthClass.medium, .wide])
    func fromMediumUpACardTakesTheLargerPadding(widthClass: HomeWidthClass) {
        #expect(HomeCard<EmptyView>.padding(for: widthClass) == AppSpacing.xl)
    }

    /// The inset never shrinks as Home widens: a wider screen never gets a tighter card.
    @Test func paddingNeverShrinksAsTheClassWidens() {
        let paddings = HomeWidthClass.allCases.map(HomeCard<EmptyView>.padding(for:))
        #expect(paddings == paddings.sorted())
    }

    // MARK: Surface

    /// Solid unless asked: every card that predates the glass — the Moon and occasions card among
    /// them (D9) — keeps D4's surface without a change at its call site.
    @MainActor @Test func aCardIsSolidUnlessItAsks() {
        #expect(HomeCard { EmptyView() }.surface == .solid)
        #expect(HomeCard(action: {}) { EmptyView() }.surface == .solid)
    }

    @MainActor @Test func aCardKeepsTheGlassItAskedFor() {
        #expect(HomeCard(surface: .glass(.soft), action: {}) { EmptyView() }.surface == .glass(.soft))
        #expect(HomeCard(surface: .glass(.faint)) { EmptyView() }.surface == .glass(.faint))
    }

    // MARK: Press

    @Test func atRestACardIsDrawnAsItIs() {
        for reduceMotion in [false, true] {
            #expect(HomeCardButtonStyle.scale(isPressed: false, reduceMotion: reduceMotion) == 1)
            #expect(HomeCardButtonStyle.opacity(isPressed: false, reduceMotion: reduceMotion) == 1)
        }
    }

    @Test func aPressScalesTheCardAndDoesNotDimIt() {
        #expect(HomeCardButtonStyle.scale(isPressed: true, reduceMotion: false) == 0.98)
        #expect(HomeCardButtonStyle.opacity(isPressed: true, reduceMotion: false) == 1)
    }

    /// Under Reduce Motion a scale is motion, so the press dims instead — and still shows.
    @Test func underReduceMotionAPressDimsAndDoesNotScale() {
        #expect(HomeCardButtonStyle.scale(isPressed: true, reduceMotion: true) == 1)
        #expect(HomeCardButtonStyle.opacity(isPressed: true, reduceMotion: true) < 1)
    }
}
