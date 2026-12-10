import Foundation
import Observation

@Observable
@MainActor
final class PrayerMonthViewModel {
    struct PlaceKey: Equatable {
        let coordinates: Coordinates
        let timeZone: TimeZone
    }

    private(set) var month: PrayerMonth?
    private(set) var kind: PrayerMonthKind
    private(set) var timeZone: TimeZone
    private(set) var today: Date
    /// The months either side, worked out when the month is loaded rather than when the toolbar
    /// asks — the toolbar asks on every redraw, and the answer only changes with `kind`.
    private(set) var previous: PrayerMonthKind?
    private(set) var next: PrayerMonthKind?

    var placeKey: PlaceKey {
        let current = place()
        return PlaceKey(coordinates: current.coordinates, timeZone: current.timeZone)
    }
    var config: CalculationConfig { calculation.config }

    @ObservationIgnored private let makeUseCase: @MainActor (TimeZone) -> GetPrayerMonthUseCase
    @ObservationIgnored private let calculation: CalculationSettings
    @ObservationIgnored private let place: @MainActor () -> PrayerPlace
    @ObservationIgnored private let clock: any ClockService
    /// The use case for the zone last asked about. It holds nothing that changes within a zone —
    /// the Hijri offset is read live by the services inside it — so building one, Umm al-Qura
    /// calendar and all, per zone rather than per question is the same answer for less.
    @ObservationIgnored private var cachedUseCase: (zone: TimeZone, useCase: GetPrayerMonthUseCase)
    /// The place's next midnight, when the marked day — and perhaps the month — turns over.
    @ObservationIgnored private var dayEnd: Date

    init(
        makeUseCase: @escaping @MainActor (TimeZone) -> GetPrayerMonthUseCase,
        calculation: CalculationSettings,
        place: @escaping @MainActor () -> PrayerPlace,
        clock: any ClockService = SystemClockService()
    ) {
        self.makeUseCase = makeUseCase
        self.calculation = calculation
        self.place = place
        self.clock = clock
        let zone = place().timeZone
        let useCase = makeUseCase(zone)
        let calendar = Calendar.gregorian(in: zone)
        let today = calendar.startOfDay(for: clock.now)
        let kind = useCase.kind(.hijri, containing: clock.now)
        timeZone = zone
        self.today = today
        self.kind = kind
        previous = useCase.previous(kind)
        next = useCase.next(kind)
        cachedUseCase = (zone, useCase)
        dayEnd = calendar.endOfDay(containing: today)
    }

    func load() {
        let current = place()
        let zone = current.timeZone
        let instant = clock.now
        let calendar = Calendar.gregorian(in: zone)
        let useCase = useCase(for: zone)
        if zone != timeZone, let first = month?.days.first?.date {
            kind = useCase.kind(kind.calendar, containing: first)
        }
        timeZone = zone
        today = calendar.startOfDay(for: instant)
        dayEnd = calendar.endOfDay(containing: today)
        month = useCase.month(kind, coordinates: current.coordinates, config: calculation.config)
        previous = useCase.previous(kind)
        next = useCase.next(kind)
    }

    /// The view owns this clock stream; leaving the pushed screen cancels it.
    ///
    /// Nothing on this page moves within a day, so it does not beat every second: it sleeps to
    /// the place's midnight, and never longer than `longestWait`. The cap is for what a sleep
    /// worked out in advance cannot see — a place picked in another zone (whose rows reload at
    /// once, through the view, but whose midnight is not the one being slept towards) or the
    /// device's clock set by hand — and a beat a minute that compares two dates costs nothing.
    func start() async {
        load()
        while !Task.isCancelled {
            var beats = clock.ticks(every: wakeInterval).makeAsyncIterator()
            guard await beats.next() != nil else { return }
            tick()
        }
    }

    /// The longest the page sleeps between looks at the clock, in seconds.
    static let longestWait: TimeInterval = 60

    /// How long until the next look: the place's midnight, if that is sooner than `longestWait`.
    /// Never under a second, so a midnight already passed cannot make the loop spin.
    var wakeInterval: Duration {
        let seconds = min(max(dayEnd.timeIntervalSince(clock.now), 1), Self.longestWait)
        return .milliseconds(Int64((seconds * 1000).rounded(.up)))
    }

    /// Turns the page over once the place's day has ended — a comparison against the midnight
    /// worked out at load, so it reads neither the place nor a calendar until there is a new day.
    /// A changed place is not this method's business: the view reloads on `placeKey`.
    func tick() {
        let instant = clock.now
        guard instant < today || instant >= dayEnd else { return }
        let wasShowingToday = month?.days.contains(where: { $0.date == today }) ?? false
        if wasShowingToday {
            kind = useCase(for: timeZone).kind(kind.calendar, containing: instant)
        }
        load()
    }

    func goPrevious() {
        guard let previous else { return }
        kind = previous
        load()
    }

    func goNext() {
        guard let next else { return }
        kind = next
        load()
    }

    func toggleCalendar() {
        kind = useCase(for: timeZone).toggled(kind, today: clock.now)
        load()
    }

    func isToday(_ day: PrayerMonthDay) -> Bool {
        day.date == today
    }

    private func useCase(for zone: TimeZone) -> GetPrayerMonthUseCase {
        if cachedUseCase.zone == zone { return cachedUseCase.useCase }
        let useCase = makeUseCase(zone)
        cachedUseCase = (zone, useCase)
        return useCase
    }
}
