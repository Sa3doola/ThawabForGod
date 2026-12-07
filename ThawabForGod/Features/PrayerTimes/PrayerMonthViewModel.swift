import Foundation
import Observation

@Observable
@MainActor
final class PrayerMonthViewModel {
    private(set) var month: PrayerMonth?
    private(set) var kind: PrayerMonthKind
    private(set) var timeZone: TimeZone
    private(set) var today: Date

    var currentPlace: PrayerPlace { place() }
    var config: CalculationConfig { calculation.config }
    var previous: PrayerMonthKind? { useCase().previous(kind) }
    var next: PrayerMonthKind? { useCase().next(kind) }

    @ObservationIgnored private let makeUseCase: @MainActor (TimeZone) -> GetPrayerMonthUseCase
    @ObservationIgnored private let calculation: CalculationSettings
    @ObservationIgnored private let place: @MainActor () -> PrayerPlace
    @ObservationIgnored private let clock: any ClockService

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
        timeZone = zone
        today = Calendar.gregorian(in: zone).startOfDay(for: clock.now)
        kind = makeUseCase(zone).kind(.hijri, containing: clock.now)
    }

    func load() {
        let current = place()
        let zone = current.timeZone
        let instant = clock.now
        let calendar = Calendar.gregorian(in: zone)
        if zone != timeZone, let first = month?.days.first?.date {
            kind = makeUseCase(zone).kind(kind.calendar, containing: first)
        }
        timeZone = zone
        today = calendar.startOfDay(for: instant)
        month = makeUseCase(zone).month(kind, coordinates: current.coordinates, config: calculation.config)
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
        kind = useCase().toggled(kind, today: clock.now)
        load()
    }

    func isToday(_ day: PrayerMonthDay) -> Bool {
        day.date == today
    }

    private func useCase() -> GetPrayerMonthUseCase { makeUseCase(timeZone) }
}
