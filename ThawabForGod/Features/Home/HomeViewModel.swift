//
//  HomeViewModel.swift
//  ThawabForGod
//

import Foundation
import Observation

/// Drives the Home screen: today's times, which prayer is current, which is next, and a
/// countdown that ticks once a second.
///
/// It holds no astronomy of its own — that all lives behind `GetPrayerScheduleUseCase`, which
/// is what lets this type be tested by handing it a mock repository and a fake clock instead
/// of waiting on a real one.
@Observable
@MainActor
final class HomeViewModel {

    /// What the screen has to show. A single value rather than a scatter of optionals and
    /// flags, so the view can `switch` over it and no impossible combination is representable.
    enum Phase: Equatable {
        case loading
        case ready(NextPrayerState)
        /// The times could not be computed — the polar case. Not an error the user can fix,
        /// so it is a state rather than an alert.
        case unavailable

        /// Whether there are times to draw. Asked by `HomeView.renderableSections`, which has to
        /// know whether the times card will draw anything *before* it builds it — an empty card
        /// in a pair or a board column costs a hole, not merely nothing.
        var isReady: Bool {
            if case .ready = self { return true }
            return false
        }
    }

    /// The whole of a "continue reading" card: where the reader stopped, and the name of the
    /// chapter it is in. The name is optional because the position is the user's data and the
    /// chapter is the corpus's — a card that says the verse but not the name is still a way back
    /// into the text.
    ///
    /// Nothing produces one until the ported Quran reader stores a reading position (M6); until
    /// then the section stays absent, which is what `nil` already means.
    struct ContinueReading: Equatable {
        let reference: VerseReference
        let surahName: String?
    }

    /// One chip in the recent-activity row: what was recorded, plus the name of the thing it
    /// refers to, resolved from the corpus when the row is loaded.
    ///
    /// The name is resolved *here* rather than stored with the activity, because storing it would
    /// freeze the language and the digit system at the moment of writing — and both are choices
    /// the user makes later and changes freely. `nil` where the corpus could not answer — a
    /// verse, chapter or preset that is no longer in it — and the chip falls back to the
    /// numbers alone rather than to a blank.
    struct RecentActivityItem: Equatable, Identifiable {
        let activity: RecentActivity
        let subject: String?

        var id: ActivityKind { activity.kind }
    }

    private(set) var phase: Phase = .loading

    #if DEBUG
    /// Keeps canvas previews on their fixed clock instead of starting the live task.
    private(set) var isPreviewSeeded = false

    func seedForPreview(
        placeName: String?,
        continueReading: ContinueReading?,
        recentActivities: [RecentActivityItem]
    ) {
        self.placeName = placeName
        self.continueReading = continueReading
        self.recentActivities = recentActivities
        isPreviewSeeded = true
    }
    #endif

    /// How Home is arranged, as the user left it.
    ///
    /// Held whole rather than as a list of kinds, because the customization screen edits *this*
    /// value and hands it back — see `reloadLayout()`.
    private(set) var layout: HomeLayout

    /// The sections to draw, in order. Already filtered to what is visible and built.
    var sections: [HomeSectionKind] { layout.visibleSections }

    /// The shortcut circles to draw, in order.
    var shortcuts: [HomeShortcut] { layout.visibleShortcuts }

    /// The last thing done in each of the Quran, the adhkar and the tasbih, most recent first.
    ///
    /// Empty until something has been done, and the section is hidden entirely when it is — a
    /// heading over nothing is worse than no heading. It still appears in the customization
    /// screen, where it says what it will show once there is something to show.
    private(set) var recentActivities: [RecentActivityItem] = []

    /// The chips Home draws: `recentActivities`, less the Quran chip while the *Continue reading*
    /// card is on screen saying the same thing (redesign P7).
    ///
    /// **Derived, never stored.** The full list stays as it was loaded, so hiding the card in the
    /// editor brings the Quran chip back on the next `reloadLayout()` with no reload of
    /// activities, and showing it again takes the chip away. Both conditions are needed: the card
    /// is drawn only when it is in the visible layout **and** there is a reading position.
    var visibleRecentActivities: [RecentActivityItem] {
        guard continueReading != nil, layout.visibleSections.contains(.continueReading) else {
            return recentActivities
        }
        return recentActivities.filter { $0.activity.kind != .quran }
    }

    /// The arrangement, minus the sections that would draw nothing.
    ///
    /// Two sections are conditional on having something to say — Continue reading before anything
    /// has been read, Recent activity before anything has been done. In one column an empty one
    /// costs nothing, but beside another card it costs a hole, and an empty section as a child of
    /// the flow would still be counted for pairing and dealing. So emptiness is resolved here,
    /// once, before `HomeFlowPlan` plans anything.
    ///
    /// Recent activity is judged on `visibleRecentActivities`, the list it draws: with Continue
    /// reading on screen, a history that is only the Quran leaves nothing, and the section goes
    /// rather than leaving a heading over an empty row (REVIEW-R2 finding 1).
    var renderableSections: [HomeSectionKind] {
        sections.filter { kind in
            switch kind {
            case .continueReading: continueReading != nil
            case .lastActivity: !visibleRecentActivities.isEmpty
            default: true
            }
        }
    }

    /// Where the reader stopped in the Quran, or `nil` if they have not started.
    ///
    /// The section is absent rather than empty when this is `nil`: a card that says "continue"
    /// when there is nothing to continue is worse than no card — the same rule the Quran tab's
    /// own version of it follows.
    private(set) var continueReading: ContinueReading?

    /// Seconds remaining until the upcoming prayer.
    ///
    /// Kept apart from `phase` deliberately. Observation tracks reads per property, so a
    /// value that changes every second only invalidates the two labels that read it — the
    /// countdown and the progress bar — and the six prayer entries beside them are left alone.
    private(set) var countdown: TimeInterval = 0

    /// The city the times are being computed for, once anything has answered.
    ///
    /// `nil` is the normal state offline, and the card is built to be complete without it. The
    /// coordinates themselves come from GPS and need no network; only the *name* does, which is
    /// why this is the one value on the screen that is allowed to simply not arrive.
    private(set) var placeName: String?

    /// What `placeName` names: the manual pick it was read from, or the point it was geocoded for.
    /// Compared with the current place before the label is kept, so a label never outlives the
    /// place it belongs to — a manual city's name over automatic times, say.
    @ObservationIgnored private var placeNameSource: PlaceNameSource?

    private enum PlaceNameSource: Equatable {
        case manual(ManualPlace)
        case geocoded(Coordinates)
    }

    /// Today's Hijri date, and anything the Islamic calendar marks on it.
    ///
    /// Outside `Phase` on purpose: the times can fail to compute — the polar case — and the
    /// date still holds. A screen that says "prayer times unavailable" should not also lose
    /// track of what day it is.
    private(set) var hijriDate: HijriDate
    private(set) var todaysEvents: [IslamicEvent]

    /// The instant the screen was last recomputed from, which is what the header's date and
    /// greeting are drawn from.
    ///
    /// Stored rather than read from the clock on demand, because a computed property reading a
    /// clock observes nothing and the header would never redraw. It moves on every recomputation
    /// — a prayer arriving, midnight passing, the app returning to the foreground — which is
    /// often enough that a greeting is never more than one prayer out of date.
    private(set) var currentDate: Date

    /// How Home says hello, by the hour of `currentDate`.
    ///
    /// On the device's clock even when the place has its own: the greeting is for the reader,
    /// who is where the phone is, not where the times are for.
    var greeting: HomeGreeting { HomeGreeting.at(currentDate, calendar: calendar) }

    /// Whose civil day and clock the screen shows: the place's (PLAN D6). A manual pick's own zone
    /// when it has one; the device's otherwise, which is every automatic place.
    ///
    /// Stored, and moved by `refresh()`, so a view that formats a time with it redraws when the
    /// reader switches between a distant city and their own position.
    private(set) var timeZone: TimeZone

    /// The name for the "Cairo time" caption, or `nil` when no caption is needed.
    ///
    /// Present only when the place's clock reads differently from the device's right now: a
    /// caption that says "Riyadh time" on a phone in Kuwait, whose clocks agree, would only make
    /// the reader wonder what is different. The manual pick's name, or the city in its zone's
    /// identifier for a map pick that resolved no name.
    private(set) var placeTimeCaptionName: String?

    /// The current night's divisions before Fajr, then the displayed day's coming night.
    /// A missing night leaves the six prayer times intact; an unavailable day has neither.
    private(set) var night: NightTimes?

    /// How the times are being calculated right now.
    ///
    /// A window onto `CalculationSettings` rather than a copy, and the reason it is exposed at
    /// all: reading it inside a view registers a dependency on the shared object, so the view
    /// can watch it with `onChange` and ask for a recompute when Settings changes it. A stored
    /// copy would observe nothing.
    var config: CalculationConfig { calculation.config }

    @ObservationIgnored private let useCase: GetPrayerScheduleUseCase
    @ObservationIgnored private let getLayout: GetHomeLayoutUseCase
    @ObservationIgnored private let tasbih: TasbihUseCase?
    @ObservationIgnored private let adhkar: GetAdhkarUseCase?
    @ObservationIgnored private let recentActivity: RecentActivityUseCase?
    @ObservationIgnored private let quranProgress: (any HomeQuranProgressProviding)?
    /// Where the times are being computed for — the seeded point until a live fix replaces it.
    ///
    /// Readable and observable so Today's pushed page follows a live fix while it stays open.
    private(set) var coordinates: Coordinates
    @ObservationIgnored private let locationService: (any LocationService)?
    /// The reader's choice of place, read each time Home looks for a position rather than once,
    /// so a pick made in Settings is what the next appearance uses.
    @ObservationIgnored private let prayerLocation: () -> PrayerLocation
    @ObservationIgnored private let placeNames: (any PlaceNameResolving)?
    @ObservationIgnored private let reachability: (any NetworkReachability)?
    @ObservationIgnored private let calculation: CalculationSettings
    @ObservationIgnored private let hijriDates: any HijriDateServicing
    @ObservationIgnored private let tips: any HomeTipReporting
    @ObservationIgnored private let clock: any ClockService
    @ObservationIgnored private let calendar: Calendar

    /// - Parameters:
    ///   - coordinates: the starting point — onboarding's seeded position, or Makkah if it was
    ///     skipped. Held as the fallback for as long as no live fix has arrived, which is also
    ///     what lets every existing test exercise a schedule without touching `locationService`
    ///     at all.
    ///   - locationService: where a live position comes from, once `start()` asks for one. `nil`
    ///     in previews and in tests that only care about the astronomy, where a fixed
    ///     `coordinates` is enough. Never prompts for permission itself — onboarding already
    ///     did, so a fix here means "already authorized", not "ask while the user is reading
    ///     prayer times."
    ///   - prayerLocation: whether the reader picked a place by hand. A manual pick is used as it
    ///     is and `locationService` is never asked; the default, automatic, is every test that
    ///     predates the choice.
    ///   - placeNames: where the city label comes from. `nil` leaves the card without one, which
    ///     is a state it is built for rather than a degraded mode.
    ///   - reachability: consulted before asking for a name, so a device with the radio off does
    ///     not make a request that can only fail. Behind a protocol so a test can be offline
    ///     without unplugging the machine it runs on.
    ///   - calculation: the shared calculation choices. Not a plain `CalculationConfig`, because
    ///     Settings can change it while this screen is alive.
    ///   - hijriDates: the Hijri conversion and the events table.
    ///   - tips: where TipKit's rule inputs are reported — one donation per appearance. Behind a
    ///     protocol so this type never imports TipKit and its tests never open a datastore.
    ///   - getLayout: which sections this user wants, in what order.
    ///   - clock: the time, and the heartbeat. Injected so tests can place themselves at any
    ///     moment of the day *and* step the countdown without sleeping — see `ClockService`.
    ///   - calendar: used only to notice that midnight has passed. Gregorian in the device's own
    ///     time zone, for the reason `PrayerTimeEngine` documents: `Calendar.current` on a device
    ///     set to the Islamic calendar answers in Hijri components, and the day boundary this
    ///     compares against is a civil one.
    init(
        useCase: GetPrayerScheduleUseCase,
        getLayout: GetHomeLayoutUseCase,
        coordinates: Coordinates,
        locationService: (any LocationService)? = nil,
        prayerLocation: @escaping () -> PrayerLocation = { .automatic },
        placeNames: (any PlaceNameResolving)? = nil,
        reachability: (any NetworkReachability)? = nil,
        hijriDates: any HijriDateServicing,
        calculation: CalculationSettings,
        tips: any HomeTipReporting = HomeTipReporter(),
        tasbih: TasbihUseCase? = nil,
        adhkar: GetAdhkarUseCase? = nil,
        recentActivity: RecentActivityUseCase? = nil,
        quranProgress: (any HomeQuranProgressProviding)? = nil,
        clock: any ClockService = SystemClockService(),
        calendar: Calendar = .gregorianLocal
    ) {
        self.useCase = useCase
        self.getLayout = getLayout
        self.tasbih = tasbih
        self.adhkar = adhkar
        self.recentActivity = recentActivity
        self.quranProgress = quranProgress
        self.coordinates = coordinates
        self.locationService = locationService
        self.prayerLocation = prayerLocation
        self.placeNames = placeNames
        self.reachability = reachability
        self.calculation = calculation
        self.hijriDates = hijriDates
        self.tips = tips
        self.clock = clock
        self.calendar = calendar

        // Resolved here rather than left optional: unlike the schedule, the Hijri date needs
        // no computation that can fail, so the screen has one from its first frame and the
        // header never flickers in behind the loading state.
        let instant = clock.now
        let zone = Self.placeTimeZone(of: prayerLocation())
        self.currentDate = instant
        self.timeZone = zone ?? calendar.timeZone
        self.hijriDate = zone.map { hijriDates.hijriComponents(for: instant, in: $0) }
            ?? hijriDates.hijriComponents(for: instant)
        self.todaysEvents = zone.map { hijriDates.islamicEvents(on: instant, in: $0) }
            ?? hijriDates.islamicEvents(on: instant)

        // Read here rather than in `start()` so the stack is in its final order on the first
        // frame. It is a synchronous read of `UserDefaults`, not a trip to a database.
        self.layout = getLayout()

        // The meta row's second line ("Cairo time") with the Hijri date and for the same reason:
        // it needs no computation that can fail, and resolving it only with the schedule made
        // the loading hero one line shorter than the ready one for a place on another clock.
        self.placeTimeCaptionName = captionName(for: prayerLocation(), zone: zone, at: instant)
    }

    /// Loads the day, then ticks until cancelled.
    ///
    /// Structured on purpose: driven from the view's `.task`, SwiftUI cancels it when the
    /// screen goes away, which ends the stream below. There is no stored `Task` to own, no
    /// `[weak self]` dance, and no timer left running behind a screen nobody is looking at.
    ///
    /// **The heartbeat starts at once, beside everything else rather than after it.** The `.task`
    /// restarts on every reappearance — a pop back from Today or the Qibla, a tab switch, every
    /// sidebar switch on the Mac — and a live fix takes from half a second to ten. With the beat
    /// queued behind the fix, the countdown stood still for that long on every return to Home.
    /// Each `async let` is awaited below, so all of it is still structured: cancelling the
    /// screen's task cancels every child, and `start()` returns only once they have all ended.
    func start() async {
        refresh()

        async let heartbeat: Void = beat()

        // One donation per appearance, which is what the "opened a few times" tip rule counts.
        // Started with the screen rather than after anything, so a screen that is dismissed
        // immediately still records the visit.
        async let visit: Void = tips.homeOpened()

        // After the first refresh, not before: the screen has something to show — the seeded
        // point, or Makkah — while this is in flight, rather than sitting on `.loading` for a
        // fix that might never come. The name follows the fix inside the same child, so it names
        // where the reader is rather than where they were seeded.
        async let place: Void = resolvePlace()

        async let activities: Void = loadQuranAndActivities()

        await heartbeat
        await visit
        await place
        await activities
    }

    /// Ticks once a second until the screen's task is cancelled, which ends the stream.
    private func beat() async {
        for await _ in clock.ticks(every: .seconds(1)) {
            tick()
        }
    }

    /// The live fix, then the name for wherever it left the screen. Reverse geocoding waits on a
    /// server, and running it here — beside the heartbeat, never in front of it — is what lets a
    /// slow answer, or one that never comes, leave the countdown alone.
    private func resolvePlace() async {
        await resolveLiveLocation()
        await resolvePlaceName()
    }

    /// Re-reads the arrangement, for when the customization screen has just been dismissed.
    ///
    /// Cheap enough to do unconditionally: one `UserDefaults` read and a decode, against a screen
    /// the user has just spent time arranging.
    func reloadLayout() {
        layout = getLayout()
    }

    /// Moves onto the reader's manual pick, or reads a live fix if the app has a location service
    /// and is already authorized.
    ///
    /// **A manual pick wins outright**: CoreLocation is not asked, so no fix can override a city
    /// the reader chose. One-shot, the same as `LocationService` itself is — no continuous tracking, matching
    /// `QiblaViewModel`'s use of the same protocol. A denial, an unauthorized state, or a
    /// failed reading all leave `coordinates` exactly where it was: the seeded point remains a
    /// defensible placeholder for prayer times in a way it never was for the Qibla arrow.
    private func resolveLiveLocation() async {
        if adoptManualPick() { return }

        guard let locationService,
              locationService.authorization == .authorized,
              let live = try? await locationService.currentCoordinates() else {
            return
        }

        // Asked again after the await: a city picked while the fix was in flight wins, and the
        // fix — which the reader has just said they do not want — is dropped.
        if adoptManualPick() { return }

        // A fix is only as good as the kilometre it was asked for, so one that lands a few
        // hundred metres from the point already on screen is the same place read twice, not a
        // move. Treating it as one recomputed the whole day for times that shift by a second or
        // two, and cleared the name over it. A manual pick is exact on purpose — it is a choice,
        // not a reading — which is why the tolerance is applied here and not in `move(to:)`.
        guard !live.isSamePlace(as: coordinates) else { return }

        move(to: live)
    }

    /// Brings Home up to settings that have just been applied (PLAN §3.3, step 3): the resolved
    /// place, the calculation (read from `CalculationSettings`, already reloaded), and the label.
    ///
    /// Synchronous: no fix is taken and nothing is geocoded. `coordinates` is
    /// `SettingsStore.prayerPlace`, which for an automatic place is the last fix the app recorded,
    /// so nothing is lost by not asking again. A label that no longer belongs to the place is
    /// cleared here, and a new one arrives on the screen's next appearance.
    func reload(coordinates point: Coordinates) {
        if point != coordinates {
            coordinates = point
        }
        refresh()
        _ = labelWithoutNetwork(for: prayerLocation())
    }

    /// Moves onto the manual pick if there is one. `true` when the choice is manual, whether or
    /// not that moved anything.
    private func adoptManualPick() -> Bool {
        guard case .manual(let place) = prayerLocation() else { return false }

        move(to: place.coordinates)
        return true
    }

    private func move(to point: Coordinates) {
        guard point != coordinates else { return }

        coordinates = point
        refresh()
    }

    /// Puts a city on the card, if there is a network and anything answers.
    ///
    /// Runs after the live fix so it names where the user actually is rather than where they
    /// were seeded. Nothing waits on it and nothing retries: a name that misses arrives on the
    /// next appearance of the screen, and until then the card is drawn without one.
    ///
    /// A label that names some other place is cleared first, **whether or not a new one can be
    /// had**: offline, after a switch from a manual city to automatic, no label is right and the
    /// old city's name is wrong.
    private func resolvePlaceName() async {
        let choice = prayerLocation()
        if labelWithoutNetwork(for: choice) { return }

        let point = coordinates
        guard let placeNames, reachability?.isOnline ?? true else { return }

        let name = await placeNames.placeName(for: point)

        // The place can have moved while the geocoder was out, and a late name for the old point
        // must not land on the new one.
        guard coordinates.isSamePlace(as: point), prayerLocation() == choice else { return }

        placeName = name
        placeNameSource = name == nil ? nil : .geocoded(point)
    }

    /// The part of naming the place that needs no network. `true` when the label is settled: a
    /// manual pick's own name, or a geocoded name that still names `coordinates`. Otherwise the
    /// old label is cleared and `false` says a geocode is wanted.
    private func labelWithoutNetwork(for choice: PrayerLocation) -> Bool {
        // A manual pick carries its own name, which is the one the reader chose it by. No
        // request, so it shows offline too.
        if case .manual(let place) = choice, let name = place.name {
            placeName = name
            placeNameSource = .manual(place)
            return true
        }

        // The same tolerance a live fix is held to: a name geocoded for a point within it still
        // names the place on screen, and clearing it there flashed "Current location" over a
        // card whose times had not moved.
        if case .geocoded(let named) = placeNameSource, named.isSamePlace(as: coordinates) {
            return true
        }

        placeName = nil
        placeNameSource = nil
        return false
    }

    /// Lets the reader finish writing its position, then reads the card and the chips.
    ///
    /// Settling first avoids the pop-versus-reload race: leaving the reader parks a write, and a
    /// read that overtook it would go on naming the place the reader opened at.
    private func loadQuranAndActivities() async {
        await quranProgress?.settle()
        await loadContinueReading()
        await loadRecentActivities()
    }

    /// The "continue reading" card: the last ayah read and its chapter's name, or nothing.
    private func loadContinueReading() async {
        guard let quranProgress, let ayah = await quranProgress.lastReadAyah() else {
            continueReading = nil
            return
        }

        let name = await quranProgress.surahName(ayah.surah, in: .current())
        continueReading = ContinueReading(reference: ayah, surahName: name)
    }

    /// Loads the recent-activity chips, resolving each one's name as it goes.
    ///
    /// Silent on failure and empty on nothing, which are the same outcome as far as the screen is
    /// concerned: no chips, no section. Sequential rather than concurrent — there are at most
    /// three, each is a single indexed read, and a task group for that would cost more to read
    /// than it saves to run.
    private func loadRecentActivities() async {
        guard let recentActivity, let activities = try? await recentActivity.recent() else {
            recentActivities = []
            return
        }

        var items: [RecentActivityItem] = []

        for activity in activities where activity.route != nil {
            items.append(
                RecentActivityItem(activity: activity, subject: await subject(of: activity))
            )
        }

        recentActivities = items
    }

    /// The name of the thing an activity refers to — a chapter, a dhikr — or `nil` where the
    /// kind's own title is the whole answer.
    private func subject(of activity: RecentActivity) async -> String? {
        switch activity.kind {
        case .quran:
            // Without a name the chip says "Quran" and the verse, which is still the way back.
            guard let quranProgress, let ref = activity.verseReference else { return nil }
            return await quranProgress.surahName(ref.surah, in: .current())

        case .adhkar:
            // The chapter titles now live in the corpus rather than in the string catalog, so
            // the chip's name is a read like the Quran's and the tasbih's. In the language the
            // chip is being drawn in, not the one the activity was recorded in.
            guard let adhkar, let id = activity.adhkarCategoryID else { return nil }
            return try? await adhkar.category(id: id)?.title(in: .current())

        case .tasbih:
            guard let tasbih, let id = activity.tasbihDhikrID else { return nil }
            // Always the Arabic phrase, whatever the interface language — the same treatment the
            // dhikr gets on its own screen. The language is only what the translation would need.
            return try? await tasbih.presets(in: .current()).first { $0.id == id }?.arabicText
        }
    }

    /// Recomputes everything from the current instant.
    ///
    /// For a manual pick with a zone, every day boundary and the Hijri date are the place's
    /// (PLAN D6). Every other place goes through the zone-less calls it always did, so an
    /// automatic place is computed exactly as before.
    func refresh() {
        let instant = clock.now
        let location = prayerLocation()
        let zone = Self.placeTimeZone(of: location)
        currentDate = instant
        timeZone = zone ?? calendar.timeZone
        placeTimeCaptionName = captionName(for: location, zone: zone, at: instant)

        // Ahead of the schedule, and outside the `do`: the date is what the day is, whether or
        // not the times worked out. It also lets the roll into a new day — which `tick()`
        // triggers by calling back into here — carry the header along with the times.
        hijriDate = zone.map { hijriDates.hijriComponents(for: instant, in: $0) }
            ?? hijriDates.hijriComponents(for: instant)
        todaysEvents = zone.map { hijriDates.islamicEvents(on: instant, in: $0) }
            ?? hijriDates.islamicEvents(on: instant)

        do {
            let schedule = try schedule(at: instant, in: zone)
            let upcoming = try upcomingPrayer(at: instant, in: zone)

            if let fajr = schedule.time(for: .fajr), instant < fajr,
               let previousDay = Calendar.gregorian(in: timeZone).date(byAdding: .day, value: -1, to: schedule.day) {
                night = (try? self.schedule(at: previousDay, in: zone))?.night
            } else {
                night = schedule.night
            }

            phase = .ready(
                NextPrayerState(
                    schedule: schedule,
                    currentPrayer: schedule.currentPrayer(at: instant),
                    upcoming: upcoming,
                    // `try?`, and deliberately so: the near end of the progress bar is the only
                    // thing here that can need a *second* day's times, and a bar that cannot be
                    // anchored is a bar drawn empty — not a card that fails to appear.
                    previous: try? previousPrayer(at: instant, in: zone),
                    timeZone: timeZone,
                    stripSchedule: stripSchedule(for: schedule, upcoming: upcoming, in: zone)
                )
            )
            countdown = max(0, upcoming.date.timeIntervalSince(instant))
        } catch {
            phase = .unavailable
            night = nil
            countdown = 0
        }
    }

    /// The day the hero's six markers draw (redesign P1, PLAN §3.8): today's, except between Isha
    /// and the place's midnight, when the countdown is for the next day's Fajr and the strip turns
    /// over with it — the next civil day's six, on the place's clock, never the device's.
    ///
    /// Read as *the day containing the upcoming Fajr*, so the place's calendar does the stepping
    /// and the answer is the same day `tick()` will roll `schedule` onto at midnight: the strip
    /// does not visibly change then. A next day whose six cannot all be computed (a polar day)
    /// leaves today's strip, which is how it has always looked after Isha. The night is not read
    /// from here: tonight stays tonight's throughout.
    private func stripSchedule(
        for schedule: PrayerSchedule,
        upcoming: UpcomingPrayer,
        in zone: TimeZone?
    ) -> PrayerSchedule {
        guard upcoming.isTomorrow,
              let next = try? self.schedule(at: upcoming.date, in: zone),
              next.day != schedule.day,
              next.times.count == schedule.times.count else {
            return schedule
        }
        return next
    }

    // `nil` is "no zone of its own": the zone-less calls, as before places had zones.

    private func schedule(at instant: Date, in zone: TimeZone?) throws -> PrayerSchedule {
        guard let zone else {
            return try useCase.schedule(for: coordinates, date: instant, config: config)
        }
        return try useCase.schedule(for: coordinates, date: instant, config: config, in: zone)
    }

    private func upcomingPrayer(at instant: Date, in zone: TimeZone?) throws -> UpcomingPrayer {
        guard let zone else {
            return try useCase.upcomingPrayer(for: coordinates, at: instant, config: config)
        }
        return try useCase.upcomingPrayer(for: coordinates, at: instant, config: config, in: zone)
    }

    private func previousPrayer(at instant: Date, in zone: TimeZone?) throws -> PassedPrayer {
        guard let zone else {
            return try useCase.previousPrayer(for: coordinates, at: instant, config: config)
        }
        return try useCase.previousPrayer(for: coordinates, at: instant, config: config, in: zone)
    }

    /// A manual pick's zone, or `nil` for every place computed in the device's.
    private static func placeTimeZone(of location: PrayerLocation) -> TimeZone? {
        guard case .manual(let place) = location else { return nil }
        return place.timeZone
    }

    private func captionName(for location: PrayerLocation, zone: TimeZone?, at instant: Date) -> String? {
        guard let zone, case .manual(let place) = location,
              zone.secondsFromGMT(for: instant) != calendar.timeZone.secondsFromGMT(for: instant) else {
            return nil
        }

        if let name = place.name, !name.isEmpty { return name }

        // "Africa/Cairo" → "Cairo", "America/Argentina/Buenos_Aires" → "Buenos Aires".
        return zone.identifier.split(separator: "/").last.map {
            $0.replacingOccurrences(of: "_", with: " ")
        }
    }

    /// Advances the countdown by one reading of the clock.
    ///
    /// Internal rather than private so tests can step time deliberately instead of sleeping.
    func tick() {
        guard case .ready(let state) = phase else { return }

        let instant = clock.now
        let remaining = state.upcoming.date.timeIntervalSince(instant)

        // Two ways the screen goes stale, and both want the same answer: recompute, never
        // decrement. The prayer has arrived — move the highlight and retarget the countdown,
        // including the roll into tomorrow's Fajr once Isha passes. Or midnight has passed while
        // the countdown was still running, which is the case a decrementing timer cannot see:
        // between Isha and Fajr the countdown is perfectly healthy and the six entries beneath it
        // belong to a day that ended hours ago.
        // The place's midnight, not the device's: a manual city's day ends on its own clock.
        let dayCalendar = timeZone == calendar.timeZone ? calendar : .gregorian(in: timeZone)

        guard remaining > 0, dayCalendar.isDate(instant, inSameDayAs: state.schedule.day) else {
            refresh()
            return
        }

        countdown = remaining
    }
}
