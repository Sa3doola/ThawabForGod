//
//  RefreshPipelineTests.swift
//  ThawabForGodTests
//

import Foundation
import SwiftUI
import Testing
@testable import ThawabForGod

/// Which widgets a refresh reloads, and which scene-phase changes ask for one at all.
@MainActor
struct RefreshPipelineTests {

    // MARK: Widget reloads follow the refill's outcome

    private func refresh(
        reporting outcome: ReminderRefreshOutcome
    ) async -> (reloads: [String], bookings: Int) {
        let notifications = MockNotificationService(status: .authorized)
        notifications.refreshOutcome = outcome
        let widgets = QuranWidgetReloadRecorder()
        var bookings = 0
        let refresher = PrayerTimesRefresher(
            notifications: notifications,
            widgets: widgets,
            scheduleNextRefresh: { bookings += 1 }
        )

        await refresher.refresh()
        return (widgets.calls, bookings)
    }

    /// Nothing changed, so nothing is redrawn — but the next background top-up is still booked,
    /// because that is what keeps the window moving on days the app is not opened.
    @Test func anUnchangedRefillReloadsNoWidget() async {
        let result = await refresh(reporting: .unchanged)

        #expect(result.reloads.isEmpty)
        #expect(result.bookings == 1)
    }

    /// A schedule change reaches the prayer widgets and leaves the Quran's two, and the Hijri
    /// date, alone.
    @Test func aScheduleChangeReloadsOnlyThePrayerKinds() async {
        let result = await refresh(reporting: .rescheduled)

        #expect(result.reloads == PrayerWidgetKind.all)
        #expect(!result.reloads.contains(QuranWidgetKind.continueReading))
        #expect(!result.reloads.contains(QuranWidgetKind.ayahOfTheDay))
        #expect(result.bookings == 1)
    }

    @Test func aRebuildReloadsEverything() async {
        let result = await refresh(reporting: .rebuilt)

        #expect(result.reloads == ["*"])
        #expect(result.bookings == 1)
    }

    // MARK: The outcome of a fingerprint change

    private func fingerprint(
        latitude: Double = 21.42,
        config: CalculationConfig = .default,
        words: String = "en",
        artwork: String = "emerald",
        zone: TimeZone = .gmt
    ) -> ReminderFingerprint {
        ReminderFingerprint(
            coordinates: Coordinates(latitude: latitude, longitude: 39.83),
            inputs: ReminderInputs(coordinates: nil, config: config, enabledPrayers: [.fajr]),
            now: PrayerTimeFixtures.day(2026, 6, 15),
            deviceTimeZone: zone,
            words: words,
            artwork: artwork
        )
    }

    @Test func outcomesSortChangesByWhoReadsThem() {
        let base = fingerprint()

        #expect(ReminderRefreshOutcome(from: nil, to: base) == .rebuilt)
        #expect(ReminderRefreshOutcome(from: base, to: fingerprint()) == .unchanged)
        #expect(ReminderRefreshOutcome(from: base, to: fingerprint(latitude: 22)) == .rescheduled)
        #expect(ReminderRefreshOutcome(
            from: base, to: fingerprint(config: CalculationConfig(method: .karachi, madhab: .hanafi))
        ) == .rescheduled)
        #expect(ReminderRefreshOutcome(from: base, to: fingerprint(words: "ar")) == .rebuilt)
        #expect(ReminderRefreshOutcome(from: base, to: fingerprint(artwork: "sand")) == .rebuilt)
        #expect(ReminderRefreshOutcome(
            from: base, to: fingerprint(zone: TimeZone(identifier: "Asia/Riyadh")!)
        ) == .rebuilt)
    }

    // MARK: Which scene-phase changes are a return

    /// Feeds `phases` to `rule` in order and collects its answers.
    private func returns(_ rule: ForegroundReturn, _ phases: [ScenePhase]) -> [Bool] {
        var rule = rule
        return phases.map { rule.observe($0) }
    }

    /// iOS: a pull of Notification Center goes `.active → .inactive → .active` and is not a
    /// return; going home and coming back passes through `.background` and is — once.
    @Test func onIOSOnlyAPassageThroughTheBackgroundCounts() {
        let answers = returns(
            ForegroundReturn(awayPhases: [.background]),
            [.inactive, .active, .inactive, .background, .inactive, .active, .active]
        )

        #expect(answers == [false, false, false, false, false, true, false])
    }

    /// The launch's own arrival at `.active` is not a return — `RootView`'s `.task` refreshes for
    /// it, and counting it too was a second full pass on every cold launch.
    @Test func theLaunchIsNotAReturn() {
        let answers = returns(ForegroundReturn(awayPhases: [.background]), [.inactive, .active])

        #expect(answers == [false, false])
    }

    /// The Mac: a window is `.active` even when it is not frontmost, so any phase that is not
    /// active is a departure, as every phase change was before.
    @Test func onTheMacAnyDepartureCounts() {
        let answers = returns(ForegroundReturn(awayPhases: [.inactive, .background]), [.inactive, .active])

        #expect(answers == [false, true])
    }
}
