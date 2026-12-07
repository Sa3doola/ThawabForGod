//
//  PlaceTimeZoneTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
import UserNotifications
@testable import ThawabForGod

// T17 (PLAN D6): a place carries its time zone. The scenario throughout is the one in the plan's
// acceptance criteria: **Cairo picked on a phone in London**, at a moment when the two cities are
// on different civil days.
//
// 22:30 UTC on 15 July 2026 is 23:30 on the 15th in London and 01:30 on the 16th in Cairo. Every
// expectation below is derived from the two zones rather than written as an offset, because
// Egypt's daylight-saving rules have changed more than once and a hard-coded "+3" would test the
// tz database rather than this code.

private let london = TimeZone(identifier: "Europe/London")!
private let cairo = TimeZone(identifier: "Africa/Cairo")!

private let londonPoint = Coordinates(latitude: 51.5074, longitude: -0.1278)
private let cairoPoint = Coordinates(latitude: 30.0444, longitude: 31.2357)

private let cairoPick = ManualPlace(
    coordinates: cairoPoint,
    name: "Cairo",
    cityID: "360630",
    timeZoneID: "Africa/Cairo"
)

/// 23:30 in London, 01:30 the next day in Cairo.
private let instant = Calendar.gregorian(in: .gmt).date(
    from: DateComponents(year: 2026, month: 7, day: 15, hour: 22, minute: 30)
)!

private func civilDay(of date: Date, in zone: TimeZone) -> DateComponents {
    Calendar.gregorian(in: zone).dateComponents([.year, .month, .day], from: date)
}

private func startOfDay(_ date: Date, in zone: TimeZone) -> Date {
    Calendar.gregorian(in: zone).startOfDay(for: date)
}

/// The device: an engine and a use case built for London, as `AppContainer` builds them for
/// whatever zone the phone is in.
private let londonEngine = PrayerTimeEngine(timeZone: london)
private let londonRepository = PrayerTimeRepository(engine: londonEngine)
private let londonUseCase = GetPrayerScheduleUseCase(repository: londonRepository, calendar: .gregorian(in: london))

// MARK: - The engine and the use case

struct PlaceTimeZoneScheduleTests {

    /// The scenario's premise, checked rather than assumed.
    @Test func londonAndCairoAreOnDifferentDays() {
        #expect(civilDay(of: instant, in: london).day == 15)
        #expect(civilDay(of: instant, in: cairo).day == 16)
    }

    /// The zone picks the civil day; nothing else about the device leaks in.
    @Test func theZonedScheduleIsThePlacesDay() throws {
        let schedule = try londonEngine.schedule(for: cairoPoint, date: instant, config: .default, in: cairo)

        #expect(schedule.day == startOfDay(instant, in: cairo))
        #expect(civilDay(of: schedule.day, in: cairo).day == 16)
    }

    /// A London device computing Cairo in Cairo's zone gets exactly what a phone in Cairo gets:
    /// the same absolute instants, to the second, and the same night.
    @Test func theZonedScheduleMatchesADeviceInThePlace() throws {
        let zoned = try londonEngine.schedule(for: cairoPoint, date: instant, config: .default, in: cairo)
        let local = try PrayerTimeEngine(timeZone: cairo).schedule(for: cairoPoint, date: instant, config: .default)

        #expect(zoned == local)
    }

    /// Without a zone, nothing changed: the engine's own zone, as before.
    @Test func theZoneLessScheduleIsTheEnginesOwnDay() throws {
        let schedule = try londonEngine.schedule(for: cairoPoint, date: instant, config: .default)

        #expect(schedule.day == startOfDay(instant, in: london))
    }

    /// At 01:30 in Cairo the next prayer is *today's* Fajr there. On London's day the same Fajr is
    /// tomorrow's, because Cairo's Isha of the 15th has long passed.
    @Test func upcomingIsCountedOnThePlacesDay() throws {
        let inCairo = try londonUseCase.upcomingPrayer(for: cairoPoint, at: instant, config: .default, in: cairo)
        let onLondonsDay = try londonUseCase.upcomingPrayer(for: cairoPoint, at: instant, config: .default)

        #expect(inCairo.prayer == .fajr)
        #expect(!inCairo.isTomorrow)
        #expect(onLondonsDay.prayer == .fajr)
        #expect(onLondonsDay.isTomorrow)
        // Two ways of reaching the same dawn: the instant is absolute.
        #expect(inCairo.date == onLondonsDay.date)
    }

    /// Before Fajr the progress bar reaches back to the previous day's Isha, and that is Cairo's
    /// 15th, not the 14th that London's calendar would step back to.
    @Test func previousIsCountedOnThePlacesDay() throws {
        let previous = try londonUseCase.previousPrayer(for: cairoPoint, at: instant, config: .default, in: cairo)
        let cairosFifteenth = try londonEngine.schedule(
            for: cairoPoint,
            date: instant.addingTimeInterval(-86_400),
            config: .default,
            in: cairo
        )

        #expect(previous.prayer == .isha)
        #expect(previous.isYesterday)
        #expect(previous.date == cairosFifteenth.time(for: .isha))
    }
}

// MARK: - The Hijri label and the clock

struct PlaceTimeZoneLabelTests {

    @Test func theHijriDateIsThePlaces() {
        let device = HijriDateService(timeZone: london, events: [])

        #expect(device.hijriComponents(for: instant, in: cairo)
                == HijriDateService(timeZone: cairo, events: []).hijriComponents(for: instant))
        #expect(device.hijriComponents(for: instant, in: cairo) != device.hijriComponents(for: instant))
    }

    @Test func eventsFollowThePlacesHijriDate() {
        let device = HijriDateService(timeZone: london, events: [])
        let cairosDay = device.hijriComponents(for: instant, in: cairo)
        let event = IslamicEvent.stub(month: cairosDay.month, day: cairosDay.day)
        let service = HijriDateService(timeZone: london, events: [event])

        #expect(service.islamicEvents(on: instant, in: cairo) == [event])
        #expect(service.islamicEvents(on: instant).isEmpty)
    }

    @Test func timesAreReadOnThePlacesClock() {
        let times = LocaleTimeFormattingService()

        #expect(times.timeString(from: instant, language: .english, system: .latin,
                                 clock: .twentyFourHour, timeZone: cairo).contains("01:30"))
        #expect(times.timeString(from: instant, language: .english, system: .latin,
                                 clock: .twentyFourHour, timeZone: london).contains("23:30"))
    }

    /// The zoned path keeps the reader's digits.
    @Test func thePlacesClockKeepsArabicIndicDigits() {
        let text = LocaleTimeFormattingService().timeString(
            from: instant, language: .arabic, system: .arabicIndic, clock: .twentyFourHour, timeZone: cairo
        )

        #expect(text.contains("٠١:٣٠"))
        #expect(!text.unicodeScalars.contains { $0.properties.numericType != nil && $0.isASCII })
    }

    @Test func theDateIsThePlacesCivilDay() {
        let times = LocaleTimeFormattingService()

        let inCairo = times.dateString(from: instant, language: .english, system: .latin, timeZone: cairo)
        let inLondon = times.dateString(from: instant, language: .english, system: .latin, timeZone: london)

        #expect(inCairo.contains("16"))
        #expect(inLondon.contains("15"))
    }

    /// The device's own zone goes through the formatters built at launch: the automatic case is
    /// byte-for-byte what it was.
    @MainActor
    @Test func theDevicesZoneFormatsAsItAlwaysDid() {
        let l10n = LocalizationManager(
            settingsStore: InMemorySettingsStore(),
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .english
        )

        #expect(l10n.timeString(instant, in: .autoupdatingCurrent) == l10n.timeString(instant))
        #expect(l10n.timeString(instant, in: .current) == l10n.timeString(instant))
        #expect(l10n.dateString(instant, in: .autoupdatingCurrent) == l10n.dateString(instant))
    }
}

// MARK: - Home

@MainActor
struct PlaceTimeZoneHomeTests {

    private func makeHome(
        location: PrayerLocation,
        coordinates: Coordinates,
        clock: TestClock = TestClock(instant),
        store: InMemorySettingsStore = InMemorySettingsStore()
    ) -> HomeViewModel {
        HomeViewModel(
            useCase: londonUseCase,
            getLayout: HomeLayoutFixtures.getLayout(),
            coordinates: coordinates,
            prayerLocation: { location },
            hijriDates: HijriDateService(timeZone: london, events: []),
            calculation: CalculationSettings(config: store.effectiveCalculationConfig(), settingsStore: store),
            tips: SpyHomeTipReporter(),
            clock: clock,
            calendar: .gregorian(in: london)
        )
    }

    private func readyState(_ home: HomeViewModel) throws -> NextPrayerState {
        guard case .ready(let state) = home.phase else {
            return try #require(nil as NextPrayerState?, "Expected a schedule, got \(home.phase)")
        }
        return state
    }

    /// The acceptance criterion: Cairo's civil day and clock, with a "Cairo time" caption.
    @Test func cairoOnALondonDeviceShowsCairosDayAndClock() throws {
        let home = makeHome(location: .manual(cairoPick), coordinates: cairoPoint)
        home.refresh()
        let state = try readyState(home)

        #expect(home.timeZone == cairo)
        #expect(state.timeZone == cairo)
        #expect(state.schedule.day == startOfDay(instant, in: cairo))
        #expect(state.upcoming.prayer == .fajr)
        #expect(!state.upcoming.isTomorrow)
        #expect(home.hijriDate == HijriDateService(timeZone: cairo, events: []).hijriComponents(for: instant))
        #expect(home.placeTimeCaptionName == "Cairo")
    }

    /// The caption as it is drawn, in both languages.
    @Test func theCaptionNamesTheCity() {
        let english = LocalizationManager(
            settingsStore: InMemorySettingsStore(),
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .english
        )

        #expect(english.string(.placeTimeCaption, "Cairo") == "Cairo time")
    }

    /// Automatic: the device's day and clock, and no caption.
    @Test func automaticIsTheDevicesDayWithNoCaption() throws {
        let home = makeHome(location: .automatic, coordinates: londonPoint)
        home.refresh()
        let state = try readyState(home)

        #expect(home.timeZone == london)
        #expect(state.schedule.day == startOfDay(instant, in: london))
        #expect(home.placeTimeCaptionName == nil)
    }

    /// A pick whose clock reads the same as the phone's needs no caption, even in another zone.
    @Test func aPickOnTheSameClockHasNoCaption() throws {
        let dublin = ManualPlace(
            coordinates: Coordinates(latitude: 53.3498, longitude: -6.2603),
            name: "Dublin",
            timeZoneID: "Europe/Dublin"
        )
        let home = makeHome(location: .manual(dublin), coordinates: dublin.coordinates)
        home.refresh()

        #expect(home.timeZone.identifier == "Europe/Dublin")
        #expect(home.placeTimeCaptionName == nil)
    }

    /// A map pick that resolved no name still says whose clock it is.
    @Test func anUnnamedPickIsCaptionedFromItsZone() {
        let unnamed = ManualPlace(coordinates: cairoPoint, name: nil, timeZoneID: "Africa/Cairo")
        let home = makeHome(location: .manual(unnamed), coordinates: cairoPoint)
        home.refresh()

        #expect(home.placeTimeCaptionName == "Cairo")
    }

    /// A pick with no zone falls back to the device's, as `prayerPlace` does.
    @Test func aPickWithoutAZoneUsesTheDevices() throws {
        let zoneless = ManualPlace(coordinates: cairoPoint, name: "Cairo")
        let home = makeHome(location: .manual(zoneless), coordinates: cairoPoint)
        home.refresh()

        #expect(home.timeZone == london)
        #expect(try readyState(home).schedule.day == startOfDay(instant, in: london))
        #expect(home.placeTimeCaptionName == nil)
    }

    /// Mid-morning in Cairo the schedule's day (Cairo's midnight) is 22:00 the evening before on
    /// London's calendar. A day check on the device's calendar would call that a new day and
    /// recompute on every tick; on the place's calendar a tick is just a tick.
    @Test func aTickInsideThePlacesDayDoesNotRecompute() throws {
        let morning = Calendar.gregorian(in: .gmt).date(
            from: DateComponents(year: 2026, month: 7, day: 15, hour: 7)
        )!
        let clock = TestClock(morning)
        let home = makeHome(location: .manual(cairoPick), coordinates: cairoPoint, clock: clock)
        home.refresh()
        let schedule = try readyState(home).schedule
        #expect(civilDay(of: schedule.day, in: london).day == 14)

        clock.advance(by: 1)
        home.tick()

        // `currentDate` moves only when the screen recomputes.
        #expect(home.currentDate == morning)
        #expect(home.countdown > 0)
    }

    /// The day turns over at Cairo's midnight, two hours before London's.
    @Test func theDayTurnsOverAtThePlacesMidnight() throws {
        let cairoMidnight = Calendar.gregorian(in: cairo).startOfDay(for: instant)
        let clock = TestClock(cairoMidnight.addingTimeInterval(-60))
        let home = makeHome(location: .manual(cairoPick), coordinates: cairoPoint, clock: clock)
        home.refresh()
        let before = try readyState(home)
        #expect(before.schedule.day == startOfDay(cairoMidnight.addingTimeInterval(-60), in: cairo))

        clock.move(to: cairoMidnight.addingTimeInterval(60))
        home.tick()

        let after = try readyState(home)
        #expect(after.schedule.day == cairoMidnight)
        // Still the 15th on the phone's own clock.
        #expect(civilDay(of: cairoMidnight.addingTimeInterval(60), in: london).day == 15)
    }
}

// MARK: - The widget

@MainActor
struct PlaceTimeZoneWidgetTests {

    private func cairoStore() -> InMemorySettingsStore {
        let store = InMemorySettingsStore()
        store.store(.manual(cairoPick))
        return store
    }

    private func timeline(_ store: InMemorySettingsStore) -> NextPrayerTimeline {
        NextPrayerTimeline(schedule: londonUseCase, settingsStore: store, timeZone: london)
    }

    /// The widget shows what Home shows: the same day, the same next prayer, the same clock.
    @Test func theWidgetMatchesHome() throws {
        let store = cairoStore()
        let entry = try #require(timeline(store).entries(from: instant).first)

        let home = HomeViewModel(
            useCase: londonUseCase,
            getLayout: HomeLayoutFixtures.getLayout(),
            coordinates: cairoPoint,
            prayerLocation: { store.prayerLocation },
            hijriDates: HijriDateService(timeZone: london, events: []),
            calculation: CalculationSettings(config: store.effectiveCalculationConfig(), settingsStore: store),
            tips: SpyHomeTipReporter(),
            clock: TestClock(instant),
            calendar: .gregorian(in: london)
        )
        home.refresh()

        guard case .schedule(let day) = entry.content, case .ready(let state) = home.phase else {
            Issue.record("Expected a schedule on both")
            return
        }

        #expect(entry.style.timeZone == cairo)
        #expect(day.times == state.times)
        #expect(day.upcoming == state.upcoming)

        let widgetClock = WidgetLocalization(entry.style).time(day.upcoming.date)
        let homeClock = LocaleTimeFormattingService().timeString(
            from: state.upcoming.date,
            language: entry.style.language,
            system: entry.style.numberSystem,
            clock: entry.style.clockFormat,
            timeZone: state.timeZone
        )
        #expect(widgetClock == homeClock)
    }

    @Test func anAutomaticWidgetIsOnTheDevicesClock() throws {
        let store = InMemorySettingsStore()
        store.recordLastKnown(londonPoint)

        let entry = try #require(timeline(store).entries(from: instant).first)

        #expect(entry.style.timeZone == london)
    }
}

// MARK: - The reminders

@MainActor
struct PlaceTimeZoneReminderTests {

    private let enabled = Set(Prayer.remindable)

    /// What a phone in Cairo would plan.
    private func referencePlan() -> [PrayerReminder] {
        PrayerReminderPlanner(repository: PrayerTimeRepository(engine: PrayerTimeEngine(timeZone: cairo)), timeZone: cairo)
            .reminders(from: instant, coordinates: cairoPoint, config: .default, enabled: enabled)
    }

    /// The acceptance criterion: the same absolute instants, and the same days in the identifiers.
    @Test func aLondonPhoneSchedulesCairosInstants() {
        let zoned = PrayerReminderPlanner(repository: londonRepository, timeZone: london)
            .reminders(from: instant, coordinates: cairoPoint, config: .default, enabled: enabled, in: cairo)
        let reference = referencePlan()

        #expect(!zoned.isEmpty)
        #expect(zoned.map(\.date) == reference.map(\.date))
        #expect(zoned.map(\.id) == reference.map(\.id))
        #expect(zoned.allSatisfy { $0.timeZone == cairo })
        // The first is Fajr on Cairo's 16th, which is still the 15th in London.
        #expect(zoned.first?.id == "prayer-reminder.2026-07-16.fajr")
    }

    /// Through the service and its triggers: the components are on the phone's calendar, and they
    /// land on the same instants.
    @Test func theTriggersFireAtThoseInstants() async throws {
        let center = FakeNotificationCenter(status: .authorized)
        let inputs = StubReminderInputs()
        inputs.inputs = ReminderInputs(coordinates: cairoPoint, config: .default, enabledPrayers: enabled, timeZone: cairo)

        let service = UserNotificationService(
            center: center,
            planner: PrayerReminderPlanner(repository: londonRepository, timeZone: london),
            content: StubReminderContent(),
            inputs: inputs,
            artwork: StubReminderArtwork(),
            timeZone: london,
            now: { instant }
        )

        await service.refreshSchedule()

        // The reminders; the window-ending notice is T5's and is checked there.
        let reminders = center.pending.values.filter { ReminderIdentifier.parse($0.identifier) != nil }
        let fireDates = try reminders.map { request in
            let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
            return try #require(Calendar.gregorian(in: london).date(from: trigger.dateComponents))
        }

        #expect(fireDates.sorted() == referencePlan().map(\.date))
    }

    @Test func theBannerStatesTheTimeOnThePlacesClock() {
        let l10n = LocalizationManager(
            settingsStore: InMemorySettingsStore(),
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .english
        )
        let content = LocalizedReminderContent(l10n: l10n)

        let zoned = content.content(for: PrayerReminder(prayer: .fajr, date: instant, id: "x", timeZone: cairo))
        let plain = content.content(for: PrayerReminder(prayer: .fajr, date: instant, id: "x"))

        #expect(zoned.subtitle == l10n.timeString(instant, in: cairo))
        #expect(zoned.presentation.timeZoneIdentifier == "Africa/Cairo")
        #expect(plain.subtitle == l10n.timeString(instant))
        #expect(plain.presentation.timeZoneIdentifier == nil)
    }

    /// The card reads the same clock out of the payload, and an older payload, written before
    /// places had zones, still decodes, on the device's clock.
    @Test func thePayloadCarriesTheZone() throws {
        let presentation = ReminderPresentation(
            subject: .prayer(.maghrib), date: instant, body: "b", timeZoneIdentifier: "Africa/Cairo"
        )

        let decoded = try #require(ReminderPresentation(userInfo: presentation.userInfo))
        #expect(decoded == presentation)
        #expect(decoded.timeZone == cairo)

        var older = presentation.userInfo
        older.removeValue(forKey: "noor.reminder.timeZone")
        let legacy = try #require(ReminderPresentation(userInfo: older))
        #expect(legacy.timeZone == nil)
    }

    @Test func aManualPicksInputsCarryItsZone() async {
        let store = InMemorySettingsStore()
        store.store(.manual(cairoPick))
        let location = MockLocationService(authorization: .authorized, coordinatesResult: .success(londonPoint))

        let inputs = await AppReminderInputs(location: location, settingsStore: store).currentInputs()

        #expect(inputs.timeZone == cairo)
    }

    /// Automatic is planned in the device's zone, through the same calls as before: no zone at all.
    @Test func automaticInputsCarryNoZone() async {
        let store = InMemorySettingsStore()
        store.recordLastKnown(londonPoint)
        let location = MockLocationService(authorization: .authorized, coordinatesResult: .success(londonPoint))

        let inputs = await AppReminderInputs(location: location, settingsStore: store).currentInputs()

        #expect(inputs.timeZone == nil)
    }
}
