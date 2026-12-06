//
//  PrayerTimeAdjustmentsTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// The reader's per-prayer corrections: that they reach Adhan, move only what they name, carry
/// the night with them, stay inside their range, and are stored only while they mean something.
///
/// The engine tests run the real library, because the claim is about the mapping into it.
struct PrayerTimeAdjustmentsTests {

    private let engine = PrayerTimeEngine(timeZone: .gmt)
    private let day = PrayerTimeFixtures.day(2026, 6, 15)

    private func schedule(_ adjustments: PrayerTimeAdjustments) throws -> PrayerSchedule {
        try engine.schedule(
            for: .makkah,
            date: day,
            config: CalculationConfig(method: .muslimWorldLeague, madhab: .shafi, adjustments: adjustments)
        )
    }

    /// Each marker's shift between two schedules, in seconds.
    private func shifts(from base: PrayerSchedule, to adjusted: PrayerSchedule) throws -> [Prayer: TimeInterval] {
        var result: [Prayer: TimeInterval] = [:]
        for prayer in Prayer.allCases {
            let before = try #require(base.time(for: prayer))
            let after = try #require(adjusted.time(for: prayer))
            result[prayer] = after.timeIntervalSince(before)
        }
        return result
    }

    // MARK: Reaching the engine

    @Test func plusOneMinuteOnFajrMovesFajrAloneBySixtySeconds() throws {
        let base = try schedule(.zero)
        let adjusted = try schedule(PrayerTimeAdjustments([.fajr: 1]))

        let moved = try shifts(from: base, to: adjusted)

        #expect(moved[.fajr] == 60)
        for prayer in Prayer.allCases where prayer != .fajr {
            #expect(moved[prayer] == 0, "\(prayer) moved")
        }
    }

    @Test(arguments: PrayerTimeAdjustments.adjustable)
    func eachPrayerMovesOnItsOwn(prayer: Prayer) throws {
        let base = try schedule(.zero)
        let adjusted = try schedule(PrayerTimeAdjustments([prayer: -7]))

        let moved = try shifts(from: base, to: adjusted)

        #expect(try #require(moved[prayer]) == -7 * 60)
        #expect(moved.filter { $0.key != prayer }.allSatisfy { $0.value == 0 })
    }

    // MARK: The night

    /// Moving Maghrib and Fajr together leaves the night the same length, so both of its marks
    /// move by exactly the same amount.
    @Test func theNightMovesWithMaghribAndFajrTogether() throws {
        let base = try #require(try schedule(.zero).night)
        let adjusted = try #require(try schedule(PrayerTimeAdjustments([.fajr: 20, .maghrib: 20])).night)

        #expect(adjusted.middleOfNight.timeIntervalSince(base.middleOfNight) == 20 * 60)
        #expect(adjusted.lastThirdOfNight.timeIntervalSince(base.lastThirdOfNight) == 20 * 60)
    }

    /// Thirty minutes off Maghrib's end of the night: the middle moves by half that and the last
    /// third by a third. Adhan rounds the result to the minute, hence the tolerance.
    @Test func theNightDividesFromTheCorrectedMaghrib() throws {
        let base = try #require(try schedule(.zero).night)
        let adjusted = try #require(try schedule(PrayerTimeAdjustments([.maghrib: 30])).night)

        let middle = adjusted.middleOfNight.timeIntervalSince(base.middleOfNight)
        let lastThird = adjusted.lastThirdOfNight.timeIntervalSince(base.lastThirdOfNight)

        #expect(abs(middle - 15 * 60) <= 60)
        #expect(abs(lastThird - 10 * 60) <= 60)
    }

    /// And from the corrected *next-day* Fajr at the other end.
    @Test func theNightEndsAtTheCorrectedFajr() throws {
        let base = try #require(try schedule(.zero).night)
        let adjusted = try #require(try schedule(PrayerTimeAdjustments([.fajr: 30])).night)

        let middle = adjusted.middleOfNight.timeIntervalSince(base.middleOfNight)
        let lastThird = adjusted.lastThirdOfNight.timeIntervalSince(base.lastThirdOfNight)

        #expect(abs(middle - 15 * 60) <= 60)
        #expect(abs(lastThird - 20 * 60) <= 60)
    }

    // MARK: The value

    @Test func correctionsAreClampedToThirtyMinutes() {
        var adjustments = PrayerTimeAdjustments([.dhuhr: 45, .asr: -90])
        #expect(adjustments.minutes(for: .dhuhr) == 30)
        #expect(adjustments.minutes(for: .asr) == -30)

        adjustments.set(31, for: .isha)
        #expect(adjustments.minutes(for: .isha) == 30)

        adjustments.set(-30, for: .isha)
        #expect(adjustments.minutes(for: .isha) == -30)
    }

    @Test func sunriseIsNotAdjustable() {
        var adjustments = PrayerTimeAdjustments([.sunrise: 10])
        adjustments.set(5, for: .sunrise)

        #expect(adjustments.isZero)
        #expect(adjustments.minutes(for: .sunrise) == 0)
        #expect(!PrayerTimeAdjustments.adjustable.contains(.sunrise))
    }

    /// Zero is stored as nothing, so two values that correct nothing are equal however built.
    @Test func zeroCorrectionsAreTheSameAsNone() {
        var adjustments = PrayerTimeAdjustments([.fajr: 4])
        adjustments.set(0, for: .fajr)

        #expect(adjustments == .zero)
        #expect(PrayerTimeAdjustments([.maghrib: 0]) == .zero)
    }
}

// MARK: - Storing

struct PrayerTimeAdjustmentsStorageTests {

    @Test func onlyCorrectedPrayersAreWritten() {
        let store = InMemorySettingsStore()

        store.store(PrayerTimeAdjustments([.fajr: 2, .isha: -3]))

        #expect(store.double(for: .adjustFajr) == 2)
        #expect(store.double(for: .adjustIsha) == -3)
        #expect(store.double(for: .adjustDhuhr) == nil)
        #expect(store.double(for: .adjustAsr) == nil)
        #expect(store.double(for: .adjustMaghrib) == nil)
    }

    /// Putting a prayer back on its computed time removes its key rather than storing zero.
    @Test func returningToZeroRemovesTheKey() {
        let store = InMemorySettingsStore()
        store.store(PrayerTimeAdjustments([.fajr: 2, .isha: -3]))

        store.store(PrayerTimeAdjustments([.isha: -3]))

        #expect(store.double(for: .adjustFajr) == nil)
        #expect(store.double(for: .adjustIsha) == -3)
    }

    @Test func correctionsRoundTrip() {
        let store = InMemorySettingsStore()
        let adjustments = PrayerTimeAdjustments([.dhuhr: 5, .asr: -1, .maghrib: 3])

        store.store(adjustments)

        #expect(store.storedAdjustments == adjustments)
    }

    /// A value from outside the range, written by some other build, still lands inside it.
    @Test func anOutOfRangeStoredValueIsClampedOnTheWayIn() {
        let store = InMemorySettingsStore()
        store.set(99.0, for: .adjustAsr)

        #expect(store.storedAdjustments.minutes(for: .asr) == 30)
    }

    /// Review wave 1, finding 3: `Int(_:)` traps on these, and the read runs in the app, the
    /// widget and every reminder refill. Not a number is no correction.
    @Test(arguments: [Double.nan, .infinity, -.infinity])
    func aNonFiniteStoredValueIsNoCorrection(value: Double) {
        let store = InMemorySettingsStore()
        store.set(value, for: .adjustAsr)

        #expect(store.storedAdjustments.minutes(for: .asr) == 0)
        #expect(store.effectiveCalculationConfig().adjustments.isZero)
    }

    /// Past `Int`'s range in either direction, which is clamped before it is converted.
    @Test(arguments: [(1e300, 30), (-1e300, -30), (Double(Int.max), 30), (-9.3e18, -30)])
    func anOversizedStoredValueIsClamped(value: Double, expected: Int) {
        let store = InMemorySettingsStore()
        store.set(value, for: .adjustIsha)

        #expect(store.storedAdjustments.minutes(for: .isha) == expected)
    }

    /// The corrections are not part of the method/madhab pair's all-or-nothing rule.
    @Test func storedConfigCarriesTheCorrections() {
        let store = InMemorySettingsStore()
        store.store(PrayerTimeAdjustments([.fajr: 3]))

        #expect(store.storedCalculationConfig == nil)
        #expect(store.effectiveCalculationConfig().adjustments.minutes(for: .fajr) == 3)

        store.set(PrayerCalculationMethod.egyptian.rawValue, for: .calculationMethod)
        store.set(AsrMadhab.hanafi.rawValue, for: .asrMadhab)

        #expect(store.storedCalculationConfig?.adjustments.minutes(for: .fajr) == 3)
    }
}

// MARK: - The recommended default

struct RecommendedCalculationConfigTests {

    @Test(arguments: [
        ("en_SA", PrayerCalculationMethod.ummAlQura),
        ("ar_EG", .egyptian),
        ("en_US", .northAmerica),
        ("en", .muslimWorldLeague)
    ])
    func anEmptyStoreMeansTheRegionsRecommendation(locale identifier: String, method: PrayerCalculationMethod) {
        let locale = Locale(identifier: identifier)

        let config = InMemorySettingsStore().effectiveCalculationConfig(locale: locale)

        #expect(config == CalculationConfig(method: method, madhab: .shafi))
        #expect(config == .recommended(for: locale))
    }

    /// Each choice falls back on its own: a stored madhab is kept when the method is unset.
    @Test func eachChoiceFallsBackOnItsOwn() {
        let store = InMemorySettingsStore()
        store.set(AsrMadhab.hanafi.rawValue, for: .asrMadhab)

        let config = store.effectiveCalculationConfig(locale: Locale(identifier: "ar_EG"))

        #expect(config.method == .egyptian)
        #expect(config.madhab == .hanafi)
    }

    @Test func storedChoicesOutrankTheRecommendation() {
        let store = InMemorySettingsStore()
        store.set(PrayerCalculationMethod.turkey.rawValue, for: .calculationMethod)
        store.set(AsrMadhab.hanafi.rawValue, for: .asrMadhab)

        let config = store.effectiveCalculationConfig(locale: Locale(identifier: "en_SA"))

        #expect(config == CalculationConfig(method: .turkey, madhab: .hanafi))
    }
}

// MARK: - The widget

/// The widget builds its own store over the App Group and reads the same keys. A correction
/// written by the app has to reach the times a Home Screen widget draws.
struct WidgetAdjustmentTests {

    @Test func theWidgetTimelineDrawsCorrectedTimes() throws {
        let store = InMemorySettingsStore()
        store.set(Coordinates.makkah.latitude, for: .latitude)
        store.set(Coordinates.makkah.longitude, for: .longitude)

        let timeline = NextPrayerTimeline(
            schedule: GetPrayerScheduleUseCase(
                repository: PrayerTimeRepository(engine: PrayerTimeEngine(timeZone: .gmt))
            ),
            settingsStore: store,
            timeZone: .gmt
        )
        let now = PrayerTimeFixtures.instant(PrayerTimeFixtures.day(2026, 6, 15), hour: 0, minute: 30)

        guard case .schedule(let before) = try #require(timeline.entries(from: now).first).content else {
            Issue.record("Expected a schedule")
            return
        }

        store.store(PrayerTimeAdjustments([.dhuhr: 4]))

        guard case .schedule(let after) = try #require(timeline.entries(from: now).first).content else {
            Issue.record("Expected a schedule")
            return
        }

        let dhuhrBefore = try #require(before.times.first { $0.prayer == .dhuhr }?.date)
        let dhuhrAfter = try #require(after.times.first { $0.prayer == .dhuhr }?.date)
        #expect(dhuhrAfter.timeIntervalSince(dhuhrBefore) == 4 * 60)
    }
}
