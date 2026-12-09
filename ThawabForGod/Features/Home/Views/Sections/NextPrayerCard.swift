//
//  NextPrayerCard.swift
//  ThawabForGod
//

import SwiftUI

/// Home's headline, and the one section that can never be hidden: which prayer is next, how long
/// is left, and the whole day underneath.
///
/// **R1's content, rearranged** (redesign T6). In reading order: where and when (the place and the
/// Hijri date, one meta row), the next prayer's name with its clock time, the countdown as the one
/// display-size number on the screen, the rail, the six markers, and tonight's two divisions. A
/// tap pushes Today. Nothing is added to R1 and nothing is taken away.
///
/// **The card is the time of day.** Its ground is `DayRamp` — the light between the marker just
/// passed and the one being counted down to — so the screen is a different colour at Fajr than at
/// Isha without a word changing. On Home the ramp has no glow (D5): on a full-width card it read
/// as a smudge, and at Isha as a sun at night. The ramp is the edge too, so there is no hairline
/// and no shadow.
///
/// **The day's six markers are inside it, not in a card of their own.** A countdown and the strip
/// it belongs to, stacked as separate cards, are one thought with a rule drawn through it. The
/// widget never made that split — see `PrayerScheduleMediumView` — and the app matches it.
///
/// **Two arrangements** (`HeroArrangement`): stacked, and at wide width split, with the words in
/// one zone and the six markers (3 × 2) and the night in the other. Both keep the reading order.
/// At an accessibility size Home's class is compact at every width, so the hero is always stacked
/// there, the strip is 3 × 2 and the night chips stack.
///
/// Everything that ticks — the countdown, the rail, the ramp's value — is in a view of its own
/// that reads `countdown`, so the six markers and the words are rebuilt when a *prayer* changes
/// rather than once a second.
struct NextPrayerCard: View {
    let viewModel: HomeViewModel
    let state: NextPrayerState

    /// Pushes today's prayer times.
    let open: () -> Void

    /// Drawn as its own loading state: `PrayerHeroPlaceholder`. The same arrangement, redacted
    /// and inert, so the two phases share one sizing rule rather than two that drift.
    var isPlaceholder = false

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.homeWidthClass) private var widthClass

    var body: some View {
        if isPlaceholder {
            placeholderHero
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(l10n.string(.prayerTimesLoading))
                .accessibilityIdentifier("home.nextPrayer.loading")
        } else {
            Button(action: open) {
                hero
            }
            // The press feedback every tappable card on Home has (P4), so the hero reads as
            // something that opens.
            .buttonStyle(.homeCard)
            .accessibilityHint(l10n.string(.todayPrayerTimesHint))
            .accessibilityIdentifier("home.nextPrayer")
        }
    }

    /// Tonight's divisions. While loading the view model has none yet, so the placeholder draws
    /// its own day's, reserving the room the ready card will most often need.
    private var night: NightTimes? {
        isPlaceholder ? state.schedule.night : viewModel.night
    }

    private var hero: some View {
        onSurface(arrangement)
    }

    /// The loading hero. Sized by the real arrangement, laid out and hidden, with the redacted copy
    /// drawn over it and clipped to it.
    ///
    /// Not simply `arrangement.redacted(reason:)`: redacted text is laid out as bars that ignore
    /// the strip's line limit and shrinking, so the redacted card measured six points short at
    /// compact and twenty-eight out at AX5 against the very same day undrawn. The hidden copy is
    /// what keeps the height exact; the bars are only paint.
    private var placeholderHero: some View {
        onSurface(
            arrangement
                .hidden()
                .overlay(alignment: .top) {
                    arrangement.redacted(reason: .placeholder)
                }
        )
    }

    private var arrangement: some View {
        Group {
            switch HeroArrangement(widthClass: widthClass) {
            case .stacked: stacked
            case .split: split
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The ramp under the card, its shape, and the ramp's palette for everything on it.
    private func onSurface(_ content: some View) -> some View {
        content
            .background { DayRampSurface(viewModel: viewModel, state: state) }
            .clipShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
            .contentShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
            // Everything inside the hero goes on reading `theme.textPrimary` and friends; what
            // changes is which palette those names resolve to. See `Theme.onDayRamp`.
            .environment(\.theme, theme.onDayRamp)
    }

    /// The card's inner margin, by Home's width class — the same one every `HomeCard` uses.
    private var padding: CGFloat { HomeCard<EmptyView>.padding(for: widthClass) }

    private var metaRow: some View {
        HeroMetaRow(
            hijriDate: viewModel.hijriDate,
            placeName: viewModel.placeName,
            placeTimeCaptionName: viewModel.placeTimeCaptionName
        )
    }

    /// The words, the countdown and the rail.
    private var headline: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            PrayerHeroHeadline(state: state)
            NextPrayerCountdown(viewModel: viewModel, state: state)
            NextPrayerRail(viewModel: viewModel, state: state)
        }
    }

    // MARK: Stacked (compact, medium, and every accessibility size)

    private var stacked: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                metaRow
                headline
            }
            // The words keep the card's margin; the strip below does not, and that is the whole
            // reason the padding is per block rather than on the card. Six columns inside a full
            // card margin on each side is a third of a 4.7-inch phone spent on white space, and at
            // that width "4:52 AM" stops shrinking and truncates instead.
            .padding(.horizontal, padding)

            DayPrayerRow(state: state)
                .padding(.horizontal, AppSpacing.sm)

            if let night {
                NightTimeChips(night: night, timeZone: state.timeZone)
                    .padding(.horizontal, padding)
            }
        }
        .padding(.top, padding)
        // Less than the top without the night: the strip's tiles carry their own vertical inset,
        // so a full margin under them would leave an empty band.
        .padding(.bottom, night == nil ? AppSpacing.md : padding)
    }

    // MARK: Split (wide)

    private var split: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            metaRow

            HStack(alignment: .top, spacing: AppSpacing.xl) {
                headline
                    .frame(maxWidth: .infinity, alignment: .leading)

                HeroRule()

                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    DayPrayerRow(state: state, columns: 3)

                    if let night {
                        NightTimeChips(night: night, timeZone: state.timeZone)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // So the rule between the zones runs the height of the taller one.
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(padding)
    }
}

/// The hero while the day is being computed: the hero itself, drawn from a placeholder day and
/// redacted (PLAN §3.8, T11).
///
/// **One sizing rule for both phases** (REVIEW-R2 finding 3). The placeholder this replaced was a
/// stack of grey bars on fixed minimum heights, 288 points at wide and 360 elsewhere, which
/// matched the ready card at no width in particular: at an accessibility size the ready card's
/// 3 × 2 strip and stacked chips are far taller, and at wide the split hero is shorter. Drawing the
/// same arrangement — meta row, headline, countdown, rail, six markers, the night — at the same
/// width class and type size makes the two the same height by construction, and
/// `PrayerHeroPlaceholderTests` measures it at compact, medium, wide and AX5.
///
/// What it cannot know before the computation finishes, and so does not reserve: a day with no
/// computable night (a polar day, where the ready card is a chip row shorter), and after Isha the
/// eyebrow's "tomorrow", which can wrap to a second line at the largest sizes. Both are rare, and
/// both are a few points rather than a different card.
struct PrayerHeroPlaceholder: View {
    let viewModel: HomeViewModel

    var body: some View {
        NextPrayerCard(viewModel: viewModel, state: .placeholder, open: {}, isPlaceholder: true)
    }
}

extension NextPrayerState {
    /// A day shaped like any other, for `PrayerHeroPlaceholder`: six times, a night, and a next
    /// prayer later today. Its words are redacted, so only its shape counts; the times are spread
    /// as a real day's are so the strip's labels take a real day's widths.
    static let placeholder: NextPrayerState = {
        let zone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let day = Date(timeIntervalSinceReferenceDate: 0)
        func at(_ hours: Double) -> Date { day.addingTimeInterval(hours * 3_600) }

        let hours: [(Prayer, Double)] = [
            (.fajr, 4.8), (.sunrise, 6.2), (.dhuhr, 12.2), (.asr, 15.6), (.maghrib, 18.4), (.isha, 19.9),
        ]
        let times = hours.map { PrayerTime(prayer: $0.0, date: at($0.1)) }
        let schedule = PrayerSchedule(
            day: day,
            times: times,
            night: NightTimes(middleOfNight: at(23.9), lastThirdOfNight: at(25.7))
        )
        return NextPrayerState(
            schedule: schedule,
            currentPrayer: .sunrise,
            upcoming: UpcomingPrayer(time: times[2], isTomorrow: false),
            previous: nil,
            timeZone: zone
        )
    }()
}

/// The hero's two arrangements. Split only at wide width — and since an accessibility size makes
/// Home's class compact at every width, never at one.
nonisolated enum HeroArrangement: Equatable, Sendable {
    case stacked
    case split

    init(widthClass: HomeWidthClass) {
        self = widthClass == .wide ? .split : .stacked
    }
}

/// The vertical rule between the split hero's two zones, in the ramp's separator ink.
///
/// A view of its own because the palette changes at the hero: `NextPrayerCard`'s own `theme` is
/// still the app's, and a rule drawn from it would come out in the app's separator grey.
private struct HeroRule: View {
    /// A hairline.
    private static let thickness: CGFloat = 1

    @Environment(\.theme) private var theme

    var body: some View {
        Rectangle()
            .fill(theme.separator)
            .frame(width: Self.thickness)
            .frame(maxHeight: .infinity)
            .accessibilityHidden(true)
    }
}

// MARK: - The ground

/// The ramp, on its own so the day's light can move without the words above it being rebuilt.
///
/// This view reads `countdown`, so Observation invalidates it once a second — but its body only
/// builds a value, and `DayRampStop` is `Equatable`, so SwiftUI re-renders the gradient and the
/// lattice underneath only when that value actually changes. The quantisation is what makes that
/// bite: rounding the fraction to sixtieths turns one repaint a second into about one a minute,
/// which is far finer than an eye can follow a gradient shifting over a three-hour window.
private struct DayRampSurface: View {
    let viewModel: HomeViewModel
    let state: NextPrayerState

    var body: some View {
        // No glow on Home (D5); the widget and the notification artwork keep theirs.
        DayRampBackground(stop: stop, showsGlow: false)
    }

    private var stop: DayRampStop {
        // No near end — the hours before the day's Fajr, where anchoring the blend would need a
        // second day's times. The light is simply the one being counted down to.
        guard let previous = state.previous else {
            return DayRamp.stop(for: state.upcoming.prayer)
        }

        let elapsed = state.progress(remaining: viewModel.countdown)
        return DayRamp.stop(
            from: previous.prayer,
            to: state.upcoming.prayer,
            elapsed: (elapsed * 60).rounded(.down) / 60
        )
    }
}

/// How full the window is, under the countdown. It fills from the leading edge, so in Arabic it
/// fills from the right.
private struct NextPrayerRail: View {
    let viewModel: HomeViewModel
    let state: NextPrayerState

    @Environment(\.theme) private var theme

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(theme.separator)

                Rectangle()
                    .fill(theme.accent.opacity(0.92))
                    .frame(width: proxy.size.width * state.progress(remaining: viewModel.countdown))
            }
        }
        .frame(height: 3)
        .clipShape(.capsule)
        // The countdown label above says this in words, and says it better.
        .accessibilityHidden(true)
    }
}

#if DEBUG
/// The hero alone, at a width, in the class Home would give that width — so an accessibility size
/// at 1100 points is the stacked hero, as it is on the real screen.
private struct HeroPreview: View {
    var width: CGFloat
    var language: AppLanguage = .english
    var scheme: ColorScheme = .light
    var typeSize: DynamicTypeSize = .large
    var moment: HomePreviewMatrix.Moment = .day
    var hasCity = true

    var body: some View {
        let _ = TipsService().configure()
        let (model, _, _) = HomePreviewMatrix.model(language: language, moment: moment, hasCity: hasCity)
        let widthClass = AppBreakpoint.homeWidthClass(width: width, isAccessibilitySize: typeSize.isAccessibilitySize)

        HomeComponentPreview(widthClass: widthClass, language: language, scheme: scheme, typeSize: typeSize) { _ in
            if case .ready(let state) = model.phase {
                NextPrayerCard(viewModel: model, state: state, open: {})
            }
        }
    }
}

#Preview("Compact · English", traits: .fixedLayout(width: 390, height: 620)) {
    HeroPreview(width: 390)
}
#Preview("Compact · Arabic", traits: .fixedLayout(width: 390, height: 620)) {
    HeroPreview(width: 390, language: .arabic)
}
#Preview("Compact · dark Arabic", traits: .fixedLayout(width: 390, height: 620)) {
    HeroPreview(width: 390, language: .arabic, scheme: .dark)
}
#Preview("Medium · English", traits: .fixedLayout(width: 700, height: 560)) {
    HeroPreview(width: 700)
}
#Preview("Medium · Arabic", traits: .fixedLayout(width: 700, height: 560)) {
    HeroPreview(width: 700, language: .arabic)
}
#Preview("Wide · English", traits: .fixedLayout(width: 1100, height: 460)) {
    HeroPreview(width: 1100)
}
#Preview("Wide · Arabic", traits: .fixedLayout(width: 1100, height: 460)) {
    HeroPreview(width: 1100, language: .arabic)
}
#Preview("After Isha · tomorrow's six", traits: .fixedLayout(width: 390, height: 620)) {
    HeroPreview(width: 390, moment: .afterIsha)
}
#Preview("No city · fallback label", traits: .fixedLayout(width: 390, height: 620)) {
    HeroPreview(width: 390, hasCity: false)
}
#Preview("Wide × AX5 · English", traits: .fixedLayout(width: 1100, height: 1400)) {
    HeroPreview(width: 1100, typeSize: .accessibility5)
}
#Preview("Wide × AX5 · Arabic", traits: .fixedLayout(width: 1100, height: 1400)) {
    HeroPreview(width: 1100, language: .arabic, typeSize: .accessibility5)
}
#endif
