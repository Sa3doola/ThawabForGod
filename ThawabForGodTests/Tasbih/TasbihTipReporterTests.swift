//
//  TasbihTipReporterTests.swift
//  ThawabForGodTests
//

import Foundation
import os
import Testing
@testable import ThawabForGod

/// The reporter's one rule: donate until the tip's threshold is met, then stop — a donation the
/// rule cannot read is a datastore write on every tap for nothing.
@MainActor
struct TasbihTipReporterTests {

    /// Counts what would have reached TipKit.
    nonisolated final class DonationCounter: Sendable {
        private let count = OSAllocatedUnfairLock(initialState: 0)

        var donations: Int { count.withLock { $0 } }

        func donate() {
            count.withLock { $0 += 1 }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func donatesUpToTheRulesThresholdAndNoFurther() async {
        let counter = DonationCounter()
        let reporter = TasbihTipReporter(donate: { counter.donate() })

        for _ in 0..<(TasbihTipReporter.donationsTheRuleReads * 5) {
            reporter.counted()
        }

        while counter.donations < TasbihTipReporter.donationsTheRuleReads {
            await Task.yield()
        }
        for _ in 0..<20 { await Task.yield() }

        #expect(counter.donations == TasbihTipReporter.donationsTheRuleReads)
    }

    /// Below the threshold every tap still counts, which is what keeps the tip appearing exactly
    /// when it did.
    @Test(.timeLimit(.minutes(1)))
    func everyTapBelowTheThresholdIsDonated() async {
        let counter = DonationCounter()
        let reporter = TasbihTipReporter(donate: { counter.donate() })

        for _ in 0..<3 {
            reporter.counted()
        }

        while counter.donations < 3 {
            await Task.yield()
        }

        #expect(counter.donations == 3)
    }
}
