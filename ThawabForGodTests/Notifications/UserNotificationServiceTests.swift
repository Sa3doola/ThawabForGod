//
//  UserNotificationServiceTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
import UserNotifications
@testable import ThawabForGod

/// Every system status the app maps, and what it maps to.
///
/// At file scope rather than as a static on the suite: `@Test(arguments:)` cannot reference a
/// member of the very type whose macro is being expanded — that is a circular reference the
/// compiler reports as an unknown attribute.
///
/// `.ephemeral` is App Clips only and **does not exist on macOS**, so it is appended rather than
/// listed inline. Without that the whole test target fails to compile for the Mac, which is how
/// it went unnoticed: the documented test command targets the iOS simulator, and CI runs the Mac
/// as a build only.
private let authorizationCases: [(UNAuthorizationStatus, NotificationAuthorization)] = {
    var cases: [(UNAuthorizationStatus, NotificationAuthorization)] = [
        (.notDetermined, .notDetermined),
        (.authorized, .authorized),
        (.provisional, .authorized),
        (.denied, .denied)
    ]

    #if os(iOS)
    cases.append((.ephemeral, .authorized))
    #endif

    return cases
}()

/// The scheduler's own half: permission, the order of operations, and the translation into
/// `UNNotificationRequest`. The window's arithmetic is `PrayerReminderPlannerTests`'.
@MainActor
struct UserNotificationServiceTests {

    private let firstDay = PrayerTimeFixtures.day(2026, 6, 15)

    private struct Context {
        let service: UserNotificationService
        let center: FakeNotificationCenter
        let inputs: StubReminderInputs
        let artwork: StubReminderArtwork
        let content: StubReminderContent
    }

    private func makeContext(
        at now: Date? = nil,
        status: UNAuthorizationStatus = .authorized,
        coordinates: Coordinates? = .makkah,
        enabledPrayers: Set<Prayer> = Set(Prayer.remindable),
        artworkURL: URL? = nil
    ) -> Context {
        let center = FakeNotificationCenter(status: status)
        let inputs = StubReminderInputs(coordinates: coordinates, enabledPrayers: enabledPrayers)
        let artwork = StubReminderArtwork(url: artworkURL)
        let dates = (0..<14).compactMap {
            PrayerTimeFixtures.calendar.date(byAdding: .day, value: $0, to: firstDay)
        }
        let instant = now ?? firstDay
        let content = StubReminderContent()

        let service = UserNotificationService(
            center: center,
            planner: PrayerReminderPlanner(
                repository: PrayerTimeFixtures.repository(days: dates),
                timeZone: .gmt
            ),
            content: content,
            inputs: inputs,
            artwork: artwork,
            timeZone: .gmt,
            now: { instant }
        )

        return Context(service: service, center: center, inputs: inputs, artwork: artwork, content: content)
    }

    // MARK: Permission

    @Test func grantedPermissionComesBackAuthorized() async {
        let context = makeContext()
        context.center.authorizationOutcome = true

        #expect(await context.service.requestAuthorization() == .authorized)
        #expect(context.center.authorizationRequestCount == 1)
    }

    @Test func refusedPermissionComesBackDenied() async {
        let context = makeContext()
        context.center.authorizationOutcome = false

        #expect(await context.service.requestAuthorization() == .denied)
    }

    /// The system throws when it cannot even ask — an unsigned build, a device policy. Reminders
    /// are optional, so that degrades rather than propagates.
    @Test func anUnaskableSystemIsTreatedAsARefusal() async {
        let context = makeContext()
        context.center.authorizationError = HTTPError.transport(URLError(.notConnectedToInternet))

        #expect(await context.service.requestAuthorization() == .denied)
    }

    /// Provisional authorization still delivers, quietly, which is enough for a reminder.
    ///
    /// `.ephemeral` is App Clips only and does not exist on macOS, so the case is added rather
    /// than listed inline — without that the whole test target fails to *compile* for macOS,
    /// which is how this went unnoticed: the documented test command targets the iOS simulator
    /// and CI runs the Mac as a build only.
    @Test(arguments: authorizationCases)
    func systemStatusMapsOntoTheAppsThreeCases(
        _ status: UNAuthorizationStatus,
        _ expected: NotificationAuthorization
    ) async {
        let context = makeContext(status: status)

        #expect(await context.service.authorizationStatus() == expected)
    }

    // MARK: Refreshing

    /// A week of five prayers, and the window-ending notice after them: 35 + 1 (PLAN §3.4).
    @Test func refreshingFillsTheWindow() async {
        let context = makeContext()

        await context.service.refreshSchedule()

        #expect(reminderIdentifiers(context.center).count == 35)
        #expect(context.center.pending[ReminderIdentifier.windowEnd] != nil)
        #expect(context.center.pending.count == 36)
    }

    /// The property the whole design rests on. Two refreshes must leave the same pending set —
    /// not a doubled one, and not one over the system's ceiling.
    @Test func refreshingTwiceLeavesTheSameSet() async {
        let context = makeContext()

        await context.service.refreshSchedule()
        let first = await context.center.pendingRequestIdentifiers()

        await context.service.refreshSchedule()
        let second = await context.center.pendingRequestIdentifiers()

        #expect(first == second)
        #expect(second.count == 36)
        #expect(second.count <= PrayerReminderPlanner.systemPendingLimit)
    }

    /// Clear then refill, in that order, so a stale window is never left alongside a fresh one:
    /// a refill after a change removes exactly what the first scheduled.
    @Test func refreshingClearsBeforeItRefills() async {
        let context = makeContext()

        await context.service.refreshSchedule()
        let first = await context.center.pendingRequestIdentifiers()
        #expect(context.center.removedIdentifiers.isEmpty)

        context.inputs.inputs = ReminderInputs(
            coordinates: .makkah,
            config: CalculationConfig(method: .egyptian, madhab: .shafi),
            enabledPrayers: Set(Prayer.remindable)
        )
        await context.service.refreshSchedule()

        #expect(context.center.removedIdentifiers.sorted() == first)
    }

    /// The inputs are read on every refresh rather than captured once — the user can move, and
    /// the method can change while the app is open.
    @Test func everyRefreshRereadsTheWorld() async {
        let context = makeContext()

        await context.service.refreshSchedule()
        context.inputs.inputs = ReminderInputs(
            coordinates: .makkah,
            config: .default,
            enabledPrayers: [.fajr]
        )
        await context.service.refreshSchedule()

        #expect(context.inputs.readCount == 2)
        #expect(reminderIdentifiers(context.center).count == 7)
    }

    @Test func disablingEveryPrayerEmptiesThePendingSet() async {
        let context = makeContext(enabledPrayers: [])

        await context.service.refreshSchedule()

        #expect(context.center.pending.isEmpty)
    }

    // MARK: Refusing to schedule

    /// Permission can be revoked in the Settings app between launches, and a window left pending
    /// for it to come back would be a window nobody is refreshing.
    @Test(arguments: [UNAuthorizationStatus.denied, .notDetermined])
    func withoutPermissionNothingIsScheduled(_ status: UNAuthorizationStatus) async {
        let context = makeContext(status: status)

        await context.service.refreshSchedule()

        #expect(context.center.pending.isEmpty)
    }

    /// The judgement call this slice makes: no position, no reminders. Home can fall back to
    /// Makkah because a wrong time on screen is visibly wrong; a notification firing at Makkah's
    /// Maghrib on a phone in London arrives while nobody is looking at the screen to notice.
    @Test func withoutCoordinatesNothingIsScheduled() async {
        let context = makeContext(coordinates: nil)

        await context.service.refreshSchedule()

        #expect(context.center.pending.isEmpty)
    }

    @Test func cancellingClearsThePendingSet() async {
        let context = makeContext()
        await context.service.refreshSchedule()

        await context.service.cancelAll()

        #expect(context.center.pending.isEmpty)
    }

    // MARK: The requests themselves

    @Test func eachRequestFiresAtItsPrayersTime() async throws {
        let context = makeContext()

        await context.service.refreshSchedule()

        let fajr = try #require(context.center.pending["prayer-reminder.2026-06-15.fajr"])
        let trigger = try #require(fajr.trigger as? UNCalendarNotificationTrigger)

        #expect(trigger.dateComponents.year == 2026)
        #expect(trigger.dateComponents.month == 6)
        #expect(trigger.dateComponents.day == 15)
        #expect(trigger.dateComponents.hour == 5)
        #expect(trigger.dateComponents.minute == 0)
        // Non-repeating: prayer times move daily, so every occurrence is its own request.
        #expect(trigger.repeats == false)
    }

    @Test func eachRequestCarriesTheProvidedText() async throws {
        let context = makeContext()

        await context.service.refreshSchedule()

        let maghrib = try #require(context.center.pending["prayer-reminder.2026-06-15.maghrib"])

        #expect(maghrib.content.title == Prayer.maghrib.rawValue)
        #expect(maghrib.content.subtitle == "subtitle")
        #expect(maghrib.content.body == "body")
    }

    // MARK: The custom presentation

    /// Without this identifier iOS never consults the content extension, and every reminder falls
    /// back to the system's own layout — silently, and identically to the extension being absent.
    @Test func eachRequestIsFiledUnderTheReminderCategory() async throws {
        let context = makeContext()

        await context.service.refreshSchedule()

        let maghrib = try #require(context.center.pending["prayer-reminder.2026-06-15.maghrib"])

        #expect(maghrib.content.categoryIdentifier == ReminderCategory.prayer.identifier)
    }

    @Test func eachRequestCarriesADecodablePayload() async throws {
        let context = makeContext()

        await context.service.refreshSchedule()

        let maghrib = try #require(context.center.pending["prayer-reminder.2026-06-15.maghrib"])
        let payload = try #require(ReminderPresentation(userInfo: maghrib.content.userInfo))

        #expect(payload.subject == .prayer(.maghrib))
        #expect(payload.body == "body")
        // The card formats this itself, so it has to be the prayer's own instant rather than a
        // string somebody already rendered — which is the whole reason the payload carries a
        // `Date` and not a time.
        #expect(payload.date == firingDate(of: try #require(maghrib.trigger)))
    }

    /// The categories have to be registered before the system will route anything to the
    /// extension, and the refresh is the only place that happens.
    @Test func refreshingRegistersTheCategories() async {
        let context = makeContext()

        await context.service.refreshSchedule()

        #expect(context.center.registeredCategories == ReminderCategory.registrations)
    }

    /// Registration happens even when there is nothing to schedule. A reader who has not granted
    /// permission yet may grant it from the Settings app, at which point the first delivery must
    /// already know where to go.
    @Test func categoriesAreRegisteredEvenWithoutPermission() async {
        let context = makeContext(status: .denied)

        await context.service.refreshSchedule()

        #expect(context.center.registeredCategories == ReminderCategory.registrations)
    }

    // MARK: Artwork

    @Test func artworkIsAskedForOncePerReminder() async {
        let context = makeContext()

        await context.service.refreshSchedule()

        // The notice has no prayer and no picture.
        #expect(context.artwork.requestedPrayers.count == reminderIdentifiers(context.center).count)
    }

    /// The trade this branch exists to make: losing the reminder to save the picture is the wrong
    /// way round, so a provider that cannot draw must not cost the window.
    @Test func aReminderSurvivesArtworkItCannotDraw() async throws {
        let context = makeContext(artworkURL: nil)

        await context.service.refreshSchedule()

        let maghrib = try #require(context.center.pending["prayer-reminder.2026-06-15.maghrib"])

        #expect(maghrib.content.attachments.isEmpty)
        #expect(reminderIdentifiers(context.center).count == 35)
    }

    /// A URL naming nothing is the same trade one step further on: `UNNotificationAttachment`
    /// throws, and the request still has to be added.
    @Test func aReminderSurvivesAnArtworkFileThatIsNotThere() async throws {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString).png")

        let context = makeContext(artworkURL: missing)

        await context.service.refreshSchedule()

        let maghrib = try #require(context.center.pending["prayer-reminder.2026-06-15.maghrib"])

        #expect(maghrib.content.attachments.isEmpty)
        #expect(reminderIdentifiers(context.center).count == 35)
    }

    // MARK: The window and the notice (PLAN §3.4, T5)

    /// Somewhere mid-week rather than at midnight: still no more than 35 reminders, and still one
    /// notice, never two.
    @Test func theWindowIsAtMostThirtyFivePlusOneNotice() async {
        let context = makeContext(at: PrayerTimeFixtures.instant(firstDay, hour: 13))

        await context.service.refreshSchedule()
        await context.service.refreshSchedule()

        #expect(reminderIdentifiers(context.center).count <= 35)
        #expect(context.center.pending.keys.filter { $0 == ReminderIdentifier.windowEnd }.count == 1)
        #expect(context.center.pending.count == reminderIdentifiers(context.center).count + 1)
    }

    /// Enabled-only replacement: a prayer switched off loses the reminders already pending for it,
    /// and the prayers left on keep theirs.
    @Test func switchingAPrayerOffRemovesItsPendingReminders() async {
        let context = makeContext()
        await context.service.refreshSchedule()
        #expect(context.center.pending["prayer-reminder.2026-06-16.asr"] != nil)

        context.inputs.inputs = ReminderInputs(coordinates: .makkah, config: .default, enabledPrayers: [.fajr, .maghrib])
        await context.service.refreshSchedule()

        let prayers = Set(reminderIdentifiers(context.center).compactMap { ReminderIdentifier.parse($0)?.prayer })
        #expect(prayers == [.fajr, .maghrib])
        #expect(reminderIdentifiers(context.center).count == 14)
        #expect(context.center.pending["prayer-reminder.2026-06-16.asr"] == nil)
        #expect(context.center.pending[ReminderIdentifier.windowEnd] != nil)
    }

    /// Clearing is scoped to the `prayer-reminder.` namespace. Something else the app has pending
    /// survives a refresh, a refresh that schedules nothing, a revoked permission and `cancelAll()`.
    @Test func unrelatedPendingRequestsSurvive() async throws {
        let context = makeContext()
        let unrelated = UNNotificationRequest(
            identifier: "quran.daily-ayah",
            content: UNMutableNotificationContent(),
            trigger: nil
        )
        try await context.center.add(unrelated)

        await context.service.refreshSchedule()
        await context.service.refreshSchedule()
        #expect(context.center.pending[unrelated.identifier] != nil)

        context.inputs.inputs = ReminderInputs(coordinates: nil, config: .default, enabledPrayers: [.fajr])
        await context.service.refreshSchedule()
        #expect(context.center.pending[unrelated.identifier] != nil)
        #expect(context.center.pending.count == 1)

        context.center.status = .denied
        await context.service.refreshSchedule()
        await context.service.cancelAll()

        #expect(context.center.pending.keys.sorted() == [unrelated.identifier])
        #expect(!context.center.removedIdentifiers.contains(unrelated.identifier))
    }

    /// The notice fires half an hour after the last reminder, in the system's own layout: no
    /// category, no picture, its own words.
    @Test func theNoticeLandsThirtyMinutesAfterTheLastReminder() async throws {
        let context = makeContext()

        await context.service.refreshSchedule()

        let reminderDates = reminderIdentifiers(context.center)
            .compactMap { context.center.pending[$0]?.trigger.flatMap(firingDate(of:)) }
        let lastReminder = try #require(reminderDates.max())
        let notice = try #require(context.center.pending[ReminderIdentifier.windowEnd])
        let noticeDate = try #require(notice.trigger.flatMap(firingDate(of:)))

        #expect(noticeDate == lastReminder.addingTimeInterval(30 * 60))
        // The seventh day's Isha, 19:30, and half an hour after it.
        #expect(noticeDate == PrayerTimeFixtures.instant(
            PrayerTimeFixtures.calendar.date(byAdding: .day, value: 6, to: firstDay)!, hour: 20
        ))
        #expect(notice.content.title == "paused")
        #expect(notice.content.body == "open the app")
        #expect(notice.content.categoryIdentifier.isEmpty)
        #expect(notice.content.attachments.isEmpty)
    }

    /// The no-background case: one refresh on day 0 and never another. Whatever iOS does or does
    /// not do in the background, the last thing the reader is told is that reminders paused.
    @Test func withoutARefillTheNoticeIsTheFinalRequest() async throws {
        let context = makeContext()

        await context.service.refreshSchedule()

        let byFiringDate = try context.center.pending.values
            .map { (id: $0.identifier, date: try #require($0.trigger.flatMap(firingDate(of:)))) }
            .sorted { $0.date < $1.date }

        #expect(byFiringDate.last?.id == ReminderIdentifier.windowEnd)
        #expect(byFiringDate.dropLast().allSatisfy { ReminderIdentifier.parse($0.id) != nil })
    }

    /// A refill a day later replaces the notice with one a day further out, so a reader who opens
    /// the app, or gets a background run, never sees it.
    @Test func aRefillPushesTheNoticeForward() async throws {
        let clock = TestClock(firstDay)
        let center = FakeNotificationCenter(status: .authorized)
        let dates = (0..<14).compactMap { PrayerTimeFixtures.calendar.date(byAdding: .day, value: $0, to: firstDay) }
        let service = UserNotificationService(
            center: center,
            planner: PrayerReminderPlanner(repository: PrayerTimeFixtures.repository(days: dates), timeZone: .gmt),
            content: StubReminderContent(),
            inputs: StubReminderInputs(),
            artwork: StubReminderArtwork(),
            timeZone: .gmt,
            now: { clock.now }
        )

        await service.refreshSchedule()
        let before = try #require(center.pending[ReminderIdentifier.windowEnd]?.trigger.flatMap(firingDate(of:)))

        // A new day is a new window, however little else changed — this is what a background
        // run relies on to extend it.
        clock.advance(by: 24 * 60 * 60)
        #expect(await service.refreshSchedule() == .rescheduled)
        let after = try #require(center.pending[ReminderIdentifier.windowEnd]?.trigger.flatMap(firingDate(of:)))

        #expect(after == before.addingTimeInterval(24 * 60 * 60))
        #expect(center.pending.keys.filter { $0 == ReminderIdentifier.windowEnd }.count == 1)
    }

    /// Nothing planned, nothing to pause: no notice when every prayer is switched off.
    @Test func noRemindersMeansNoNotice() async {
        let context = makeContext(enabledPrayers: [])

        await context.service.refreshSchedule()

        #expect(context.center.pending[ReminderIdentifier.windowEnd] == nil)
    }

    // MARK: Skipping a refill that would change nothing

    /// The first refill of a process is always a whole one, and says so — there is nothing to
    /// compare it with, and whatever is pending may have been left by another build.
    @Test func theFirstRefreshIsAFullRebuild() async {
        let context = makeContext()

        #expect(await context.service.refreshSchedule() == .rebuilt)
        #expect(context.center.addedIdentifiers.count == 36)
    }

    /// The case the fingerprint exists for: a return to the foreground with nothing changed. No
    /// request is removed, none is added, and no picture is copied for one.
    @Test func unchangedInputsLeaveThePendingWindowAlone() async {
        let context = makeContext()
        await context.service.refreshSchedule()
        let before = context.center.pending.keys.sorted()
        let artworkAsked = context.artwork.requestedPrayers.count
        context.center.clearHistory()

        let outcome = await context.service.refreshSchedule()

        #expect(outcome == .unchanged)
        #expect(context.center.removedIdentifiers.isEmpty)
        #expect(context.center.addedIdentifiers.isEmpty)
        #expect(context.artwork.requestedPrayers.count == artworkAsked)
        #expect(context.center.pending.keys.sorted() == before)
    }

    /// The system can drop a request on its own. Nothing changed, so the window is not rebuilt —
    /// but the one request that went missing is put back, and nothing else is touched.
    @Test func aLostRequestIsTheOnlyOneAddedBack() async {
        let context = makeContext()
        await context.service.refreshSchedule()
        context.center.lose("prayer-reminder.2026-06-17.asr")
        context.center.clearHistory()

        let outcome = await context.service.refreshSchedule()

        #expect(outcome == .unchanged)
        #expect(context.center.addedIdentifiers == ["prayer-reminder.2026-06-17.asr"])
        #expect(context.center.removedIdentifiers.isEmpty)
        #expect(context.center.pending.count == 36)
    }

    /// The window-ending notice is a request like any other: lost, it comes back on its own.
    @Test func aLostNoticeIsAddedBack() async {
        let context = makeContext()
        await context.service.refreshSchedule()
        context.center.lose(ReminderIdentifier.windowEnd)
        context.center.clearHistory()

        await context.service.refreshSchedule()

        #expect(context.center.addedIdentifiers == [ReminderIdentifier.windowEnd])
    }

    /// A change of *when* — here the method — refills the whole window, and is reported as a
    /// schedule change rather than a rebuild, so only the prayer widgets are reloaded.
    @Test func aChangedScheduleInputRefillsInFull() async {
        let context = makeContext()
        await context.service.refreshSchedule()
        context.center.clearHistory()

        context.inputs.inputs = ReminderInputs(
            coordinates: .makkah,
            config: CalculationConfig(method: .egyptian, madhab: .shafi),
            enabledPrayers: Set(Prayer.remindable)
        )
        let outcome = await context.service.refreshSchedule()

        #expect(outcome == .rescheduled)
        #expect(context.center.removedIdentifiers.count == 36)
        #expect(context.center.addedIdentifiers.count == 36)
    }

    /// How a reminder is worded and drawn is part of the fingerprint too, and reported as a
    /// rebuild: the language, digits and accent are read by every widget, not only the prayers'.
    @Test func changedWordsOrArtworkRefillAndReportARebuild() async {
        let context = makeContext()
        await context.service.refreshSchedule()

        context.content.signature = "ar|arab|١:٠٥ م"
        #expect(await context.service.refreshSchedule() == .rebuilt)

        context.artwork.signature = "sand"
        context.center.clearHistory()
        #expect(await context.service.refreshSchedule() == .rebuilt)
        #expect(context.center.addedIdentifiers.count == 36)
    }

    /// A fix that wanders by tens of metres is the same place; a move across town is not.
    @Test func positionJitterIsNotAChange() async {
        let context = makeContext()
        await context.service.refreshSchedule()
        let makkah = Coordinates.makkah

        context.inputs.inputs = ReminderInputs(
            coordinates: Coordinates(latitude: makkah.latitude + 0.0003, longitude: makkah.longitude - 0.0003),
            config: .default,
            enabledPrayers: Set(Prayer.remindable)
        )
        #expect(await context.service.refreshSchedule() == .unchanged)

        context.inputs.inputs = ReminderInputs(
            coordinates: Coordinates(latitude: makkah.latitude + 0.2, longitude: makkah.longitude),
            config: .default,
            enabledPrayers: Set(Prayer.remindable)
        )
        #expect(await context.service.refreshSchedule() == .rescheduled)
    }

    /// `cancelAll()` empties the window, so the refresh after it cannot be skipped as unchanged.
    @Test func aRefreshAfterCancellingRefillsInFull() async {
        let context = makeContext()
        await context.service.refreshSchedule()
        await context.service.cancelAll()
        context.center.clearHistory()

        #expect(await context.service.refreshSchedule() == .rebuilt)
        #expect(context.center.pending.count == 36)
    }

    /// Permission taken away and given back: the refresh in between clears, and the one after it
    /// refills, rather than trusting a fingerprint for a window that is no longer there.
    @Test func aRevokedPermissionForgetsTheLastFill() async {
        let context = makeContext()
        await context.service.refreshSchedule()

        context.center.status = .denied
        #expect(await context.service.refreshSchedule() == .rebuilt)
        #expect(context.center.pending.isEmpty)

        context.center.status = .authorized
        #expect(await context.service.refreshSchedule() == .rebuilt)
        #expect(context.center.pending.count == 36)
    }

    /// The pending prayer reminders, without the window-ending notice.
    private func reminderIdentifiers(_ center: FakeNotificationCenter) -> [String] {
        center.pending.keys.filter { ReminderIdentifier.parse($0) != nil }.sorted()
    }

    /// The instant a calendar trigger will fire at, read back out through the same calendar the
    /// service built it with.
    private func firingDate(of trigger: UNNotificationTrigger) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt

        return (trigger as? UNCalendarNotificationTrigger)
            .flatMap { calendar.date(from: $0.dateComponents) }
    }

    /// Today's past prayers are the planner's rule, asserted here as well because it is the
    /// pending set — what the system will actually deliver — that has to be right.
    @Test func aRefreshLateInTheDaySchedulesOnlyWhatIsLeft() async {
        let context = makeContext(at: PrayerTimeFixtures.instant(firstDay, hour: 13))

        await context.service.refreshSchedule()

        let today = context.center.pending.keys.filter { $0.contains("2026-06-15") }
        #expect(Set(today) == [
            "prayer-reminder.2026-06-15.asr",
            "prayer-reminder.2026-06-15.maghrib",
            "prayer-reminder.2026-06-15.isha"
        ])
    }
}
