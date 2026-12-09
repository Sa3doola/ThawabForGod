//
//  NextPrayerCardHeadline.swift
//  ThawabForGod
//

import SwiftUI
import TipKit // `.popoverTip(_:)`; MEMBER_IMPORT_VISIBILITY means it is not re-exported

// The words on the hero's ramp: the meta row, the next prayer's name and time, and the countdown.
// Each reads `theme.textPrimary` like everything else in the app; the hero has already swapped the
// palette for `Theme.onDayRamp`, so those names resolve to the fixed on-ramp ink here.

/// Where and when: the place, the Hijri date, and — when the place keeps a different clock from
/// the phone — whose clock the times are on.
///
/// **Never empty, and the same height whether or not the city has arrived** (§3.8). The city is
/// the resolved name or, until one is known, "Current location": a name needs a geocode, a geocode
/// needs the network, and an automatic place that was never named offline is an existing R1
/// limitation this records rather than hides. Either way the line is occupied from the first frame,
/// so a name arriving late replaces text rather than pushing the page down.
///
/// One line with tail truncation at ordinary sizes. At an accessibility size it **wraps** instead:
/// the place, the date and the caption each get a full line, because one truncated line at AX5
/// would be one misleading line.
struct HeroMetaRow: View {
    let hijriDate: HijriDate
    let placeName: String?
    /// The city whose clock the times are on, when it is not the device's. See
    /// `HomeViewModel.placeTimeCaptionName`.
    let placeTimeCaptionName: String?

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                if typeSize.isAccessibilitySize {
                    place
                    date
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                        place
                            .lineLimit(1)
                        Spacer(minLength: AppSpacing.sm)
                        // The date gives way last: it is the half of the row that is never late.
                        date
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }

                // Every time on this card is on the place's clock. When that is not the clock on
                // the reader's phone, say so, or "Maghrib 4:55 PM" reads as a time two hours away.
                if let placeTimeCaptionName {
                    Label(l10n.string(.placeTimeCaption, placeTimeCaptionName), systemImage: "clock")
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
            }

            // The hero opens Today; the chevron says so (P4). A directional symbol, so it points
            // left in Arabic without any help.
            Image(systemName: "chevron.forward")
                .appFont(.footnote, weight: .semibold)
                .accessibilityHidden(true)
        }
        .appFont(.footnote, weight: .medium)
        .foregroundStyle(theme.textSecondary)
        .accessibilityElement(children: .combine)
    }

    private var place: some View {
        Label {
            Text(verbatim: placeLabel)
        } icon: {
            Image(systemName: "location.fill")
        }
    }

    private var placeLabel: String {
        if let placeName, !placeName.isEmpty { return placeName }
        return l10n.string(.homeLocationFallback)
    }

    private var date: some View {
        Text(HijriDateLabel.text(for: hijriDate, l10n: l10n))
            // Anchored on the date, because the date is what the tip is about. A popover mirrors
            // for Arabic by itself: it is placed relative to its anchor.
            .popoverTip(HomeHijriDateTip(
                titleText: l10n.string(.tipHomeHijriTitle),
                messageText: l10n.string(.tipHomeHijriMessage)
            ))
    }
}

/// The eyebrow, and the next prayer's name with its clock time.
///
/// "Tomorrow" is merged into the eyebrow ("NEXT PRAYER · TOMORROW") rather than given a line of
/// its own, so the name and the countdown under it are reached a row sooner (ref 4). The name is
/// the title; the clock time sits on its baseline, smaller and secondary, so the countdown below
/// stays the one large number.
struct PrayerHeroHeadline: View {
    let state: NextPrayerState

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The eyebrow symbol's box: the caption's own size, scaled as the caption is.
    ///
    /// The symbol is the upcoming prayer's, and the six are not one height — `sun.max` and
    /// `sun.haze` stand taller than `sunrise` — so left to itself the eyebrow, and the hero with
    /// it, grew or shrank by up to six points each time a prayer arrived, and the loading hero
    /// could never match the ready one (REVIEW-R2 finding 3). A box shorter than the caption's
    /// line leaves the words to decide the height; the symbol is drawn centred in it as before.
    @ScaledMetric(relativeTo: .caption) private var eyebrowSymbolHeight = AppTextStyle.caption.nominalSize

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Label {
                Text(eyebrow)
                    .appFont(.caption, weight: .bold)
                    .textCase(.uppercase)
            } icon: {
                Image(systemName: state.upcoming.prayer.symbol)
                    .imageScale(.small)
                    .frame(height: eyebrowSymbolHeight)
            }
            .foregroundStyle(theme.textSecondary)

            // Side by side on one baseline; stacked at an accessibility size, where the two
            // together are wider than any phone.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    name
                    time
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                    name
                    Spacer(minLength: AppSpacing.sm)
                    time
                }
            }
        }
        .accessibilityElement(children: .combine)
        // Its own name. A combined element otherwise takes its children's identifier, and two
        // elements answering to `home.nextPrayer.time` broke the prayer-times smoke test.
        .accessibilityIdentifier("home.nextPrayer.headline")
    }

    private var eyebrow: String {
        let label = l10n.string(.nextPrayerLabel)
        return state.upcoming.isTomorrow ? l10n.string(.nextPrayerTomorrowEyebrow, label) : label
    }

    private var name: some View {
        Text(l10n.string(state.upcoming.prayer.labelKey))
            .appFont(.title, weight: .bold)
            .foregroundStyle(theme.textPrimary)
    }

    private var time: some View {
        Text(l10n.timeString(state.upcoming.date, in: state.timeZone))
            .appFont(.title3, weight: .semibold)
            .foregroundStyle(theme.textSecondary)
            .monospacedDigit()
            .accessibilityIdentifier("home.nextPrayer.time")
    }
}

/// The countdown: the screen's one display-size number.
///
/// The ticking half, split out on purpose. Observation tracks reads per property, and this is one
/// of only three views that read `countdown` — so the once-a-second change invalidates this block,
/// the rail and the ramp's value, not the headline and not the six markers.
struct NextPrayerCountdown: View {
    let viewModel: HomeViewModel
    let state: NextPrayerState

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        Text(l10n.countdownString(viewModel.countdown))
            .appFont(.display, weight: .bold)
            .foregroundStyle(theme.textPrimary)
            // Digits vary in width as they tick; a monospaced set stops the label jittering.
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // Read as a sentence rather than as six digits and two colons. VoiceOver would
            // otherwise say "two colon five seven colon zero three" every second.
            .accessibilityLabel(spokenRemaining)
            .contentTransition(.numericText())
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityIdentifier("home.nextPrayer.countdown")
            .animation(.snappy, value: viewModel.countdown)
    }

    /// "2 hours 57 minutes until Asr".
    ///
    /// `Duration`'s own unit style rather than the app's digit formatter, and it is the one place
    /// that is right: this string is *spoken*, never drawn, so what matters is that the units are
    /// worded and inflected correctly in the user's language — which is a job for the locale, not
    /// for a choice about which glyphs to print.
    private var spokenRemaining: String {
        let remaining = Duration.seconds(max(0, viewModel.countdown))
            .formatted(
                .units(allowed: [.hours, .minutes], width: .wide, maximumUnitCount: 2)
                    .locale(l10n.locale)
            )

        return l10n.string(
            .countdownAccessibility,
            remaining,
            l10n.string(state.upcoming.prayer.labelKey)
        )
    }
}
