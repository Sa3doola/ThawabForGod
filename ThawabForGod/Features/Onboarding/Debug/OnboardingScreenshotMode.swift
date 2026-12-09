//
//  OnboardingScreenshotMode.swift
//  ThawabForGod
//

#if DEBUG
import Foundation
import TipKit

/// `-screenshotMode YES`: the app in a known state for onboarding's screenshots (plan §4).
///
/// **Nothing touches the reader's data.** The container gets an in-memory settings store and
/// in-memory SwiftData, seeded below, so a capture run leaves the simulator's real install as it
/// was. The day is fixed — Friday 6 March 2026, about 17 Ramadan 1447 by the app's own calendar
/// (`OnboardingScreenshotModeTests` pins what it actually is) — the place is Makkah, every
/// reminder is on, and onboarding is already done.
enum OnboardingScreenshotMode {
    /// 09:41 on Friday 6 March 2026, local time — the time the status bar is overridden to.
    nonisolated static let instant: Date = {
        var components = DateComponents()
        components.year = 2026
        components.month = 3
        components.day = 6
        components.hour = 9
        components.minute = 41
        return Calendar(identifier: .gregorian).date(from: components) ?? Date(timeIntervalSince1970: 1_772_779_260)
    }()

    /// The container a screenshot launch runs on.
    @MainActor
    static func makeContainer(options: OnboardingLaunchOptions) -> AppContainer {
        var strings: [SettingsKey: String] = [
            .calculationMethod: PrayerCalculationMethod.ummAlQura.rawValue,
            .asrMadhab: AsrMadhab.shafi.rawValue,
        ]
        // Forced for this launch only: the store is in memory, so nothing is persisted.
        if let appearance = options.appearance {
            strings[.appearance] = appearance.rawValue
        }
        let store = InMemorySettingsStore(
            strings: strings,
            doubles: [
                .onboardingSeenVersion: 1,
                .latitude: Coordinates.makkah.latitude,
                .longitude: Coordinates.makkah.longitude,
            ]
        )
        let persistence = (try? PersistenceController(inMemory: true)) ?? .makeDefault()
        let container = AppContainer(
            settingsStore: store,
            persistence: persistence,
            locationService: ScreenshotLocationService(),
            clock: ScreenshotClock(),
            tipsService: ScreenshotTipsService(),
            fallbackCoordinates: .makkah
        )
        Task { await seed(container) }
        return container
    }

    /// Two bookmarks, a reading position on page 50 (3:1, where Āl ʿImrān opens), and recent
    /// activity.
    ///
    /// **The order is a race being won on purpose.** This runs beside Home's first load, which
    /// reads the reading position and then recent activity, once each. Home leaves the Quran chip
    /// out while Continue reading is on screen, so a read that caught only the Quran's activity
    /// drew no Recent activity at all — one launch in a few, which made the Home UI tests flaky.
    /// So the reading position goes first, as it always did, and then the adhkar's activity ahead
    /// of the Quran's: whichever of the two Home catches, the section it draws is the same.
    @MainActor
    private static func seed(_ container: AppContainer) async {
        container.quranUserData.setBookmarked(true, ayah: VerseReference(surah: 2, verse: 255))
        container.quranUserData.setBookmarked(true, ayah: VerseReference(surah: 18, verse: 10))
        container.quranUserData.recordReadingPosition(VerseReference(surah: 3, verse: 1))
        await container.quranUserData.flushReadingPosition()

        await container.recentActivity.record(RecentActivity(
            kind: .adhkar, subject: "morning", progressValue: 8, progressTotal: 24, occurredAt: instant
        ))
        await container.recentActivity.record(RecentActivity(
            kind: .quran, subject: "3:1", progressValue: 50, progressTotal: 604, occurredAt: instant
        ))
    }
}

/// A clock stopped at the screenshot instant. It still ticks, so countdowns run their loops, but
/// every tick reports the same moment and nothing on screen moves between captures.
nonisolated struct ScreenshotClock: ClockService {
    var now: Date { OnboardingScreenshotMode.instant }

    func ticks(every interval: Duration) -> AsyncStream<Date> {
        AsyncStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: interval)
                    continuation.yield(OnboardingScreenshotMode.instant)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Always in Makkah. Without it Home resolves the simulator's own position and every
/// screenshot shows somebody else's prayer times.
@MainActor
final class ScreenshotLocationService: LocationService {
    let authorization: LocationAuthorization = .authorized

    func requestWhenInUseAuthorization() async -> LocationAuthorization { .authorized }

    func currentCoordinates() async throws -> Coordinates { .makkah }
}

/// The real tips service with every tip hidden: a popover over a screenshot is noise.
@MainActor
final class ScreenshotTipsService: TipsServicing {
    private let base = TipsService()

    func configure() {
        Tips.hideAllTipsForTesting()
        base.configure()
    }

    func resetAll() {
        base.resetAll()
    }

    func invalidate(_ tip: any Tip, reason: Tips.InvalidationReason) {
        base.invalidate(tip, reason: reason)
    }
}
#endif
