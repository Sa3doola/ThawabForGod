//
//  TodayPrayerTimesView.swift
//  ThawabForGod
//

import SwiftUI

/// Today's six times and, when available, the two divisions of tonight.
struct TodayPrayerTimesView: View {
    let viewModel: TodayPrayerTimesViewModel
    var showSettings: () -> Void = {}
    var showCalendar: () -> Void = {}

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text(l10n.dateString(viewModel.day, in: viewModel.timeZone))
                        .appFont(.title3, weight: .semibold)
                        .foregroundStyle(theme.textPrimary)

                    Text(HijriDateLabel.text(for: viewModel.hijriDate, l10n: l10n))
                        .appFont(.subheadline)
                        .foregroundStyle(theme.textSecondary)

                    if let placeName = viewModel.placeName {
                        Text(placeName)
                            .appFont(.subheadline)
                            .foregroundStyle(theme.textSecondary)
                    }

                    if let captionName = viewModel.placeTimeCaptionName {
                        Text(l10n.string(.placeTimeCaption, captionName))
                            .appFont(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .padding(.vertical, AppSpacing.xs)
            }

            content
        }
        .navigationTitle(l10n.string(.todayPrayerTimesTitle))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: showCalendar) {
                    Label(l10n.string(.prayerMonthTitle), systemImage: "calendar")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button(action: showSettings) {
                    Label(l10n.string(.prayerSettingsTitle), systemImage: "gearshape")
                }
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task { await viewModel.start() }
        .onChange(of: viewModel.currentPlace) { _, _ in viewModel.load() }
        .onChange(of: viewModel.config) { _, _ in viewModel.load() }
        .alert(
            viewModel.explaining.map { l10n.string($0.labelKey) } ?? "",
            isPresented: Binding(
                get: { viewModel.explaining != nil },
                set: { if !$0 { viewModel.explaining = nil } }
            )
        ) {
            Button(l10n.string(.doneAction), role: .cancel) {}
        } message: {
            if let prayer = viewModel.explaining {
                Text(l10n.string(prayer.explanationKey))
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)

        case .ready(let schedule):
            Section {
                ForEach(schedule.times) { time in
                    TodayPrayerRow(viewModel: viewModel, time: time)
                }
            }

            if let night = viewModel.night {
                Section(l10n.string(.nightSectionTitle)) {
                    nightRow(.middleOfNightLabel, night.middleOfNight)
                    nightRow(.lastThirdOfNightLabel, night.lastThirdOfNight)
                }
            } else {
                Section(l10n.string(.nightSectionTitle)) {
                    Text(l10n.string(.nightUnavailableNote))
                        .appFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                }
            }

        case .unavailable:
            Text(l10n.string(.prayerTimesUnavailable))
                .appFont(.callout)
                .foregroundStyle(theme.textSecondary)
        }
    }

    private func nightRow(_ key: L10nKey, _ date: Date) -> some View {
        HStack {
            Text(l10n.string(key))
                .appFont(.body)
                .foregroundStyle(theme.textPrimary)
            Spacer(minLength: AppSpacing.sm)
            Text(l10n.timeString(date, in: viewModel.timeZone))
                .appFont(.body)
                .foregroundStyle(theme.textSecondary)
                .monospacedDigit()
        }
    }
}

private struct TodayPrayerRow: View {
    let viewModel: TodayPrayerTimesViewModel
    let time: PrayerTime

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        let standing = viewModel.standing(of: time)
        HStack(spacing: AppSpacing.md) {
            Circle()
                .fill(dotColor(standing))
                .frame(width: standing == .next ? 12 : 9,
                       height: standing == .next ? 12 : 9)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(l10n.string(time.prayer.labelKey))
                .appFont(.body)
                .foregroundStyle(theme.textPrimary)

            Button {
                viewModel.explaining = time.prayer
            } label: {
                Image(systemName: "info.circle")
                    .foregroundStyle(theme.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(l10n.string(.aboutThisPrayerAction))

            Spacer(minLength: AppSpacing.sm)

            VStack(alignment: .trailing, spacing: AppSpacing.xxs) {
                Text(l10n.timeString(time.date, in: viewModel.timeZone))
                    .appFont(.body)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()

                // A passed prayer has nothing left to count, so it does not carry the one view
                // here that reads the clock.
                if standing != .passed {
                    TodayCountdownLabel(viewModel: viewModel, time: time)
                }
            }

            if let isReminding = viewModel.isReminding(time.prayer) {
                Image(systemName: isReminding ? "bell" : "bell.slash")
                    .appFont(.footnote)
                    .foregroundStyle(isReminding ? theme.accent : theme.separator)
                    .accessibilityLabel(l10n.string(isReminding ? .reminderOnLabel : .reminderOffLabel))
            }
        }
    }

    private func dotColor(_ standing: TodayPrayerTimesViewModel.Standing) -> Color {
        switch standing {
        case .next: theme.accent
        case .passed: theme.textSecondary.opacity(0.5)
        case .upcoming: theme.separator
        }
    }
}

/// `in 1:23:45` under a prayer's time — the only view on the page that reads the clock, so the
/// per-second tick redraws this line and not the row around it.
private struct TodayCountdownLabel: View {
    let viewModel: TodayPrayerTimesViewModel
    let time: PrayerTime

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        if let remaining = viewModel.remaining(until: time) {
            Text(l10n.string(.inTimeLabel, l10n.countdownString(remaining)))
                .appFont(.caption)
                .foregroundStyle(theme.textSecondary)
                .monospacedDigit()
        }
    }
}

#Preview("Today with night times") {
    TodayPrayerTimesPreview.view(.full)
}

#Preview("Night times unavailable") {
    TodayPrayerTimesPreview.view(.noNight)
}

#Preview("Prayer times unavailable") {
    TodayPrayerTimesPreview.view(.unavailable)
}

#Preview("Arabic, Arabic-Indic digits") {
    TodayPrayerTimesPreview.view(.full, arabic: true)
}

private enum TodayPrayerTimesPreview {
    enum State { case full, noNight, unavailable }

    static func view(_ state: State, arabic: Bool = false) -> some View {
        let store = InMemorySettingsStore()
        let language: AppLanguage = arabic ? .arabic : .english
        let l10n = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: language
        )
        let cairo = BundledOfflineCityRepository().city(id: OfflineCityIDs.cairo)
        let zone = cairo?.timeZone ?? .gmt
        let instant = Calendar.gregorian(in: .gmt).date(
            from: DateComponents(year: 2026, month: 6, day: 15, hour: 13)
        )!
        let day = Calendar.gregorian(in: zone).startOfDay(for: instant)
        let schedule = PrayerSchedule(
            day: day,
            times: [
                (.fajr, 5), (.sunrise, 6), (.dhuhr, 12),
                (.asr, 15), (.maghrib, 18), (.isha, 20)
            ].map { prayer, hour in
                PrayerTime(prayer: prayer, date: Calendar.gregorian(in: zone).date(byAdding: .hour, value: hour, to: day)!)
            },
            night: state == .full ? NightTimes(
                middleOfNight: Calendar.gregorian(in: zone).date(byAdding: .hour, value: 23, to: day)!,
                lastThirdOfNight: Calendar.gregorian(in: zone).date(byAdding: .hour, value: 25, to: day)!
            ) : nil
        )
        let model = TodayPrayerTimesViewModel(
            useCase: GetPrayerScheduleUseCase(repository: Repository(schedule: state == .unavailable ? nil : schedule)),
            calculation: CalculationSettings(config: .default, settingsStore: store),
            hijriDates: HijriDateService(timeZone: zone, events: []),
            place: {
                PrayerPlace(
                    coordinates: cairo?.coordinates ?? .makkah,
                    timeZone: zone,
                    name: cairo?.name(in: language),
                    isManual: true
                )
            },
            captionName: { cairo?.name(in: language) },
            clock: Clock(now: instant)
        )

        return NavigationStack { TodayPrayerTimesView(viewModel: model) }
            .themed(ThemeManager(settingsStore: store))
            .localized(l10n)
            .environment(\.locale, Locale(identifier: arabic ? "ar" : "en"))
            .environment(\.layoutDirection, arabic ? .rightToLeft : .leftToRight)
    }

    private nonisolated struct Repository: PrayerTimeRepositoring {
        let schedule: PrayerSchedule?

        func schedule(
            for coordinates: Coordinates,
            date: Date,
            config: CalculationConfig,
            in timeZone: TimeZone
        ) throws -> PrayerSchedule {
            guard let schedule else { throw PrayerTimeError.notComputable(date) }
            return schedule
        }
    }

    private nonisolated struct Clock: ClockService {
        let now: Date
        func ticks(every interval: Duration) -> AsyncStream<Date> {
            AsyncStream { $0.finish() }
        }
    }
}
