#if DEBUG
import SwiftUI

/// Fixed, synchronous Home states for the canvas. No preview starts the live Home task.
@MainActor
enum HomePreviewMatrix {
    /// `loading` is the first frame: the view model built, its day not yet computed.
    enum Moment { case day, afterIsha, unavailable, loading }

    static func model(
        language: AppLanguage = .english,
        moment: Moment = .day,
        hasCity: Bool = true,
        hasNight: Bool = true
    ) -> (HomeViewModel, HijriCalendarViewModel, InMemorySettingsStore) {
        let store = InMemorySettingsStore()
        let zone = TimeZone(identifier: "Africa/Cairo")!
        let calendar = Calendar.gregorian(in: zone)
        let hour = moment == .afterIsha ? 21 : 13
        let now = calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: hour))!
        let coordinates = Coordinates(latitude: 30.0626, longitude: 31.2497)
        let city = ManualPlace(
            coordinates: coordinates,
            name: hasCity ? (language == .arabic ? "القاهرة" : "Cairo") : nil,
            timeZoneID: zone.identifier
        )
        let clock = FixedClock(now: now)
        let repository = PreviewPrayerRepository(hasNight: hasNight, unavailable: moment == .unavailable)
        let schedule = GetPrayerScheduleUseCase(repository: repository, calendar: calendar)
        let calculation = CalculationSettings(config: .default, settingsStore: store)
        let hijri = HijriDateService(timeZone: zone, events: [])
        let date = hijri.hijriComponents(for: now)
        let event = IslamicEvent(id: "preview_event", nameKey: .homeSectionIslamicCalendar,
                                 noteKey: nil, month: date.month, day: date.day)
        let eventDates = HijriDateService(timeZone: zone, events: [event])
        let model = HomeViewModel(
            useCase: schedule,
            getLayout: GetHomeLayoutUseCase(repository: HomeLayoutRepository(settingsStore: store)),
            coordinates: coordinates,
            prayerLocation: { .manual(city) },
            hijriDates: eventDates,
            calculation: calculation,
            tips: SilentTips(),
            clock: clock,
            calendar: calendar
        )
        if moment != .loading {
            model.reload(coordinates: coordinates)
        }
        let reading = HomeViewModel.ContinueReading(
            reference: VerseReference(surah: 1, verse: 1),
            surahName: language == .arabic ? "الفاتحة" : "Al-Fatiha"
        )
        let activities = [
            HomeViewModel.RecentActivityItem(
                activity: .quran(VerseReference(surah: 1, verse: 1), of: 7, at: now),
                subject: reading.surahName
            ),
            HomeViewModel.RecentActivityItem(
                activity: .adhkar(categoryID: "morning", completed: 10, of: 34, at: now.addingTimeInterval(-60)),
                subject: language == .arabic ? "أذكار الصباح" : "Morning adhkar"
            ),
            HomeViewModel.RecentActivityItem(
                activity: .tasbih(dhikrID: "subhanallah", count: 12, of: 33, at: now.addingTimeInterval(-120)),
                subject: "سبحان الله"
            )
        ]
        model.seedForPreview(placeName: city.name, continueReading: reading, recentActivities: activities)
        let months = HijriCalendarService()
        let calendarModel = HijriCalendarViewModel(
            calendar: months,
            occasions: ResolveOccasionDatesUseCase(repository: EmptyOccasionsRepository(), calendar: months),
            moon: GetMoonInfoUseCase(moon: AstronomicalMoonCalculator(), schedule: schedule),
            hijriDates: eventDates,
            settingsStore: store,
            coordinates: { coordinates },
            config: { .default },
            clock: clock,
            timeZone: zone
        )
        return (model, calendarModel, store)
    }

    static func variants(
        width: CGFloat,
        language: AppLanguage = .english,
        scheme: ColorScheme = .light,
        typeSize: DynamicTypeSize = .large,
        moment: Moment = .day,
        hasCity: Bool = true,
        hasNight: Bool = true
    ) -> some View {
        let _ = TipsService().configure()
        let (model, calendar, store) = model(
            language: language, moment: moment, hasCity: hasCity, hasNight: hasNight
        )
        let localization = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )
        if language == .arabic { localization.select(numberSystem: .arabicIndic) }

        return NavigationStack {
            HomeView(viewModel: model, open: { _ in }, showPrayerTimes: {}, customize: {}, calendar: calendar)
        }
        .frame(width: width)
        .themed(ThemeManager(settingsStore: store))
        .localized(localization)
        .environment(\.layoutDirection, language == .arabic ? .rightToLeft : .leftToRight)
        .preferredColorScheme(scheme)
        .environment(\.dynamicTypeSize, typeSize)
    }

    static func hero(language: AppLanguage = .english, hasNight: Bool = true, hasCity: Bool = true) -> some View {
        let _ = TipsService().configure()
        let (model, _, store) = model(language: language, hasCity: hasCity, hasNight: hasNight)
        let localization = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )
        if language == .arabic { localization.select(numberSystem: .arabicIndic) }
        return Group {
            if case .ready(let state) = model.phase {
                NextPrayerCard(viewModel: model, state: state, open: {})
            }
        }
        .padding()
        .themed(ThemeManager(settingsStore: store))
        .localized(localization)
        .environment(\.layoutDirection, language == .arabic ? .rightToLeft : .leftToRight)
    }

    private nonisolated struct PreviewPrayerRepository: PrayerTimeRepositoring {
        let hasNight: Bool
        let unavailable: Bool

        func schedule(for coordinates: Coordinates, date: Date, config: CalculationConfig,
                      in timeZone: TimeZone) throws -> PrayerSchedule {
            if unavailable { throw PrayerTimeError.notComputable(date) }
            let calendar = Calendar.gregorian(in: timeZone)
            let day = calendar.startOfDay(for: date)
            let hours: [(Prayer, Int)] = [
                (.fajr, 5), (.sunrise, 6), (.dhuhr, 12),
                (.asr, 15), (.maghrib, 18), (.isha, 20)
            ]
            let times = hours.map { prayer, hour in
                PrayerTime(prayer: prayer, date: calendar.date(byAdding: .hour, value: hour, to: day)!)
            }
            let night = hasNight ? NightTimes(
                middleOfNight: calendar.date(byAdding: .hour, value: 24, to: day)!,
                lastThirdOfNight: calendar.date(byAdding: .hour, value: 26, to: day)!
            ) : nil
            return PrayerSchedule(day: day, times: times, night: night)
        }
    }

    private nonisolated struct FixedClock: ClockService {
        let now: Date
        func ticks(every interval: Duration) -> AsyncStream<Date> {
            AsyncStream { $0.finish() }
        }
    }

    private nonisolated struct SilentTips: HomeTipReporting {
        func homeOpened() async {}
        func countingDownToTomorrow(_ isCountingDown: Bool) {}
    }

    private nonisolated struct EmptyOccasionsRepository: IslamicOccasionsRepositoring {
        func occasions() -> [IslamicOccasion] { [] }
    }
}
#endif
