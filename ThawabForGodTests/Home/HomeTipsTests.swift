//
//  HomeTipsTests.swift
//  ThawabForGodTests
//

import Testing
@testable import ThawabForGod

/// Home's tip identities. TipKit remembers a dismissal by id, so these are promises: a renamed id
/// re-shows a tip to everyone who dismissed it, and a reused one inherits somebody else's
/// dismissal.
struct HomeTipsTests {

    /// Redesign T6 retired the tomorrow tip with the grey strip it explained. Nothing Home
    /// registers may carry its id again.
    @Test func theTomorrowTipIsNotRegistered() {
        #expect(!HomeTipID.all.contains("home_tomorrows_prayer"))
        #expect(HomeTipID.retired.contains("home_tomorrows_prayer"))
    }

    @Test func noRegisteredIdIsARetiredOne() {
        #expect(Set(HomeTipID.all).isDisjoint(with: HomeTipID.retired))
    }

    @Test func everyRegisteredIdIsUnique() {
        #expect(Set(HomeTipID.all).count == HomeTipID.all.count)
    }

    /// The Hijri tip stays, re-anchored on the date in the hero's meta row, under the id it has
    /// always had — so a reader who dismissed it does not see it again.
    @Test func theHijriTipKeepsItsId() {
        let tip = HomeHijriDateTip(titleText: "", messageText: "")

        #expect(tip.id == "home_hijri_date")
        #expect(HomeTipID.all.contains(tip.id))
    }
}
