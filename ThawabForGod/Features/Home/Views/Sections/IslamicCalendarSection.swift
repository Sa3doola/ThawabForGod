//
//  IslamicCalendarSection.swift
//  ThawabForGod
//

import SwiftUI

/// Tonight's moon and what is coming up — one card that opens the calendar.
///
/// **It says nothing the hero already says** (redesign P7). The Hijri date is in the hero's meta
/// row and the Gregorian date under the title, so this card carries neither. It leads with the
/// occasion when there is one — today's, or the next within `lookAheadDays` — and otherwise with
/// the Hijri **month and year**, which is the calendar's own answer to "where are we" without
/// repeating the day. Under it, the moon's phase and how much of it is lit, and the moon itself.
///
/// **No accent on the words** (P12): accent means action, active or progress, and a date is
/// none of those. The card's affordance is its chevron, from `HomeCard`.
///
/// It reads the calendar's own view model rather than recomputing, so Home and the calendar
/// screen cannot disagree about the date, the Hijri offset or which occasion is next. `day` is
/// Home's own notion of now: passing it in is what makes the card redraw when Home does at
/// midnight, instead of showing yesterday until something else invalidates it.
struct IslamicCalendarSection: View {
    let calendar: HijriCalendarViewModel
    let day: Date
    let open: (AppRoute) -> Void

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let today = calendar.today
        let moon = calendar.moon(on: today)
        let phase = l10n.string(moon.phase.labelKey)
        let percent = l10n.string(.moonPercentValue, l10n.string(Int((moon.illuminatedFraction * 100).rounded())))

        HomeCard(
            eyebrow: l10n.string(.homeSectionIslamicCalendar),
            accessibilityHint: l10n.string(.homeCalendarHint),
            action: { open(.hijriCalendar(selecting: nil)) }
        ) {
            HStack(alignment: .center, spacing: AppSpacing.md) {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text(leadLine(today))
                        .appFont(.headline)
                        .foregroundStyle(theme.textPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(l10n.string(.homeCalendarMoonLine, phase, percent))
                        .appFont(.footnote)
                        .foregroundStyle(theme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // At accessibility sizes the words need the width; the moon line says it all.
                if !dynamicTypeSize.isAccessibilitySize {
                    MoonTile(
                        illuminatedFraction: moon.illuminatedFraction,
                        isWaxing: moon.isWaxing,
                        hemisphere: calendar.hemisphere
                    )
                }
            }
        }
        .accessibilityIdentifier("home.islamicCalendar")
    }

    /// The occasion when there is one, otherwise the Hijri month and year.
    private func leadLine(_ today: Date) -> String {
        switch calendar.cardOccasion(lookAheadDays: Self.lookAheadDays) {
        case .today(let occasion):
            return l10n.string(.homeCalendarTodayLine, l10n.string(occasion.nameKey))
        case .upcoming(let occasion, let days):
            return l10n.string(.homeCalendarNextLine, l10n.string(occasion.nameKey), l10n.daysAwayString(days))
        case nil:
            let date = calendar.hijriDate(of: today)
            // One run, so the bidi algorithm orders the month and the year for the reading
            // direction — the same composition `HijriDateText` uses for the full date.
            return "\(l10n.string(date.month.labelKey)) \(l10n.string(date.year, grouped: false))"
        }
    }

    /// How far ahead the card is willing to look. Further than a week it stops being news and
    /// becomes clutter; the calendar screen has the full list.
    static let lookAheadDays = 7
}

/// The moon on the night's ramp, as a tile inside the card.
///
/// Hidden from VoiceOver: the moon line beside it already says the phase and how much is lit, and
/// the card is read as one element.
private struct MoonTile: View {
    let illuminatedFraction: Double
    let isWaxing: Bool
    let hemisphere: MoonHemisphere

    /// Scaled with the text it sits beside, so the tile keeps its proportion to the words.
    @ScaledMetric(relativeTo: .headline) private var diameter: CGFloat = 48

    var body: some View {
        MoonView(
            illuminatedFraction: illuminatedFraction,
            isWaxing: isWaxing,
            hemisphere: hemisphere,
            accessibilityText: ""
        )
        .frame(width: diameter, height: diameter)
        .padding(AppSpacing.sm)
        .background { DayRampBackground(stop: DayRamp.stop(for: .isha), showsGlow: false) }
        .clipShape(.rect(cornerRadius: AppRadius.md, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Previews

#if DEBUG
private struct IslamicCalendarPreview: View {
    let width: CGFloat
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var withOccasion = false

    var body: some View {
        let widthClass = AppBreakpoint.homeWidthClass(width: width, isAccessibilitySize: false)
        let calendar = withOccasion
            ? Self.calendarNearAnOccasion()
            : HomePreviewMatrix.model(language: language).1

        HomeComponentPreview(widthClass: widthClass, language: language, scheme: scheme) { _ in
            if widthClass == .compact {
                IslamicCalendarSection(calendar: calendar, day: calendar.today, open: { _ in })
            } else {
                // Half the page, as the flow layout pairs it.
                HStack(alignment: .top, spacing: HomeFlowPlan.cardGap(widthClass)) {
                    Color.clear
                    IslamicCalendarSection(calendar: calendar, day: calendar.today, open: { _ in })
                }
            }
        }
    }

    /// The bundled occasions, three days before Eid al-Fitr 1447.
    private static func calendarNearAnOccasion() -> HijriCalendarViewModel {
        let zone = TimeZone(identifier: "Africa/Cairo")!
        let now = Calendar.gregorian(in: zone).date(from: DateComponents(year: 2026, month: 3, day: 17, hour: 13))!
        let months = HijriCalendarService()
        let schedule = GetPrayerScheduleUseCase(
            repository: PrayerTimeRepository(engine: PrayerTimeEngine(timeZone: zone)),
            calendar: .gregorian(in: zone)
        )
        return HijriCalendarViewModel(
            calendar: months,
            occasions: ResolveOccasionDatesUseCase(repository: BundledOccasionsRepository(), calendar: months),
            moon: GetMoonInfoUseCase(moon: AstronomicalMoonCalculator(), schedule: schedule),
            hijriDates: HijriDateService(timeZone: zone, events: []),
            settingsStore: InMemorySettingsStore(),
            coordinates: { Coordinates(latitude: 30.0626, longitude: 31.2497) },
            config: { .default },
            clock: PreviewClock(now: now),
            timeZone: zone
        )
    }

    private nonisolated struct PreviewClock: ClockService {
        let now: Date
        func ticks(every interval: Duration) -> AsyncStream<Date> { AsyncStream { $0.finish() } }
    }
}

#Preview("Compact, EN", traits: .fixedLayout(width: 390, height: 200)) {
    IslamicCalendarPreview(width: 390)
}

#Preview("Compact, AR", traits: .fixedLayout(width: 390, height: 200)) {
    IslamicCalendarPreview(width: 390, language: .arabic)
}

#Preview("Compact, AR, dark", traits: .fixedLayout(width: 390, height: 200)) {
    IslamicCalendarPreview(width: 390, language: .arabic, scheme: .dark)
}

#Preview("Compact, occasion, EN", traits: .fixedLayout(width: 390, height: 200)) {
    IslamicCalendarPreview(width: 390, withOccasion: true)
}

#Preview("Compact, occasion, AR", traits: .fixedLayout(width: 390, height: 200)) {
    IslamicCalendarPreview(width: 390, language: .arabic, withOccasion: true)
}

#Preview("Medium, EN", traits: .fixedLayout(width: 700, height: 200)) {
    IslamicCalendarPreview(width: 700)
}

#Preview("Medium, AR", traits: .fixedLayout(width: 700, height: 200)) {
    IslamicCalendarPreview(width: 700, language: .arabic)
}

#Preview("Wide, EN", traits: .fixedLayout(width: 1100, height: 200)) {
    IslamicCalendarPreview(width: 1100, withOccasion: true)
}

#Preview("Wide, AR", traits: .fixedLayout(width: 1100, height: 200)) {
    IslamicCalendarPreview(width: 1100, language: .arabic, withOccasion: true)
}
#endif
