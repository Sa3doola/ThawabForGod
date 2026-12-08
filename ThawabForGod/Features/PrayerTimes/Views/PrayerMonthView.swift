import SwiftUI

struct PrayerMonthView: View {
    @State private var viewModel: PrayerMonthViewModel

    init(viewModel: PrayerMonthViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            monthNavigation

            ScrollViewReader { proxy in
                List {
                    Section {
                        if let month = viewModel.month {
                            Text(l10n.prayerMonthRange(month.otherCalendarRange, in: viewModel.timeZone))
                                .appFont(.subheadline)
                                .foregroundStyle(theme.textSecondary)
                        }

                        Button { viewModel.toggleCalendar() } label: {
                            Label(
                                l10n.string(viewModel.kind.calendar == .hijri ? .gregorianMonthOption : .hijriMonthOption),
                                systemImage: "calendar"
                            )
                        }
                    }

                    if let month = viewModel.month {
                        ForEach(month.days) { day in
                            dayRow(day)
                                .id(day.date)
                                .listRowBackground(viewModel.isToday(day) ? theme.accent.opacity(0.12) : nil)
                        }
                    }
                }
                .onChange(of: viewModel.month?.kind) { _, _ in scrollToToday(proxy) }
                .onChange(of: viewModel.placeKey) { _, _ in viewModel.load() }
                .onChange(of: viewModel.config) { _, _ in viewModel.load() }
                .task { await viewModel.start() }
            }
        }
        .navigationTitle(l10n.string(.prayerMonthTitle))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private var monthNavigation: some View {
        HStack {
            Button { viewModel.goPrevious() } label: {
                Label(l10n.string(.previousMonthAction), systemImage: "chevron.backward")
            }
            .buttonStyle(.borderless)
            .disabled(viewModel.previous == nil)
            Spacer()
            Text(monthTitle)
                .appFont(.title3, weight: .semibold)
                .accessibilityIdentifier("prayerMonth.heading")
            Spacer()
            Button { viewModel.goNext() } label: {
                Label(l10n.string(.nextMonthAction), systemImage: "chevron.forward")
            }
            .buttonStyle(.borderless)
            .disabled(viewModel.next == nil)
        }
        .labelStyle(.iconOnly)
        .padding(AppSpacing.md)
    }

    private var monthTitle: String {
        switch viewModel.kind {
        case .hijri(let key):
            return l10n.string(.prayerMonthHeadingFormat,
                               l10n.string(key.month.labelKey), l10n.calendarNumberString(key.year))
        case .gregorian(let key):
            let calendar = Calendar.gregorian(in: viewModel.timeZone)
            guard let date = calendar.date(from: DateComponents(year: key.year, month: key.month, day: 1)) else { return "" }
            return l10n.string(.prayerMonthHeadingFormat,
                               l10n.monthName(date, in: viewModel.timeZone),
                               l10n.calendarNumberString(key.year))
        }
    }

    private func dayRow(_ day: PrayerMonthDay) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack {
                Text(l10n.dateString(day.date, in: viewModel.timeZone))
                    .appFont(.headline)
                if viewModel.isToday(day) {
                    Text(l10n.string(.calendarToday))
                        .appFont(.caption, weight: .semibold)
                        .foregroundStyle(theme.accent)
                }
                Spacer()
                Text(HijriDateLabel.text(for: day.hijri, l10n: l10n))
                    .appFont(.subheadline)
                    .foregroundStyle(theme.textSecondary)
            }

            if let schedule = day.schedule {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: AppSpacing.xs) {
                    ForEach(schedule.times) { time in
                        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                            Text(l10n.string(time.prayer.labelKey))
                                .appFont(.caption)
                                .foregroundStyle(theme.textSecondary)
                            Text(l10n.timeString(time.date, in: viewModel.timeZone))
                                .appFont(.subheadline)
                                .monospacedDigit()
                        }
                    }
                }
            } else {
                Text(verbatim: "—")
                    .foregroundStyle(theme.textSecondary)
                    .accessibilityLabel(l10n.string(.prayerTimesUnavailable))
            }
        }
        .padding(.vertical, AppSpacing.xs)
    }

    private func scrollToToday(_ proxy: ScrollViewProxy) {
        guard let day = viewModel.month?.days.first(where: viewModel.isToday) else { return }
        Task { @MainActor in proxy.scrollTo(day.date, anchor: .center) }
    }
}

#Preview("Hijri month") {
    PrayerMonthPreview.view()
}

#Preview("Gregorian month") {
    PrayerMonthPreview.view(gregorian: true)
}

#Preview("Arabic RTL, Arabic-Indic digits") {
    PrayerMonthPreview.view(arabic: true)
}

private enum PrayerMonthPreview {
    static func view(gregorian: Bool = false, arabic: Bool = false) -> some View {
        let store = InMemorySettingsStore()
        let language: AppLanguage = arabic ? .arabic : .english
        let l10n = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )
        if arabic { l10n.select(numberSystem: .arabicIndic) }
        let zone = TimeZone(identifier: "Africa/Cairo") ?? .gmt
        let instant = Calendar.gregorian(in: zone).date(from: DateComponents(year: 2026, month: 7, day: 15))!
        let model = PrayerMonthViewModel(
            makeUseCase: { zone in
                GetPrayerMonthUseCase(
                    repository: Repository(),
                    hijriCalendar: HijriCalendarService(timeZone: zone),
                    hijriDates: HijriDateService(timeZone: zone, events: []),
                    timeZone: zone
                )
            },
            calculation: CalculationSettings(config: .default, settingsStore: store),
            place: { PrayerPlace(coordinates: .makkah, timeZone: zone, name: nil, isManual: true) },
            clock: Clock(instant)
        )
        model.load()
        if gregorian { model.toggleCalendar() }
        return NavigationStack { PrayerMonthView(viewModel: model) }
            .themed(ThemeManager(settingsStore: store))
            .localized(l10n)
            .environment(\.locale, Locale(identifier: arabic ? "ar" : "en"))
            .environment(\.layoutDirection, arabic ? .rightToLeft : .leftToRight)
    }

    private nonisolated struct Repository: PrayerTimeRepositoring {
        func schedule(for coordinates: Coordinates, date: Date, config: CalculationConfig, in timeZone: TimeZone) throws -> PrayerSchedule {
            let calendar = Calendar.gregorian(in: timeZone)
            let times: [(Prayer, Int)] = [(.fajr, 5), (.sunrise, 6), (.dhuhr, 12), (.asr, 15), (.maghrib, 18), (.isha, 20)]
            return PrayerSchedule(day: date, times: times.map { prayer, hour in
                PrayerTime(prayer: prayer, date: calendar.date(byAdding: .hour, value: hour, to: date)!)
            })
        }
    }

    private nonisolated struct Clock: ClockService {
        let now: Date
        init(_ now: Date) { self.now = now }
        func ticks(every interval: Duration) -> AsyncStream<Date> { AsyncStream { $0.finish() } }
    }
}
