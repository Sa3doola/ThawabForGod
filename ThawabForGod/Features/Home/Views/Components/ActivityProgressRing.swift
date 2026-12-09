//
//  ActivityProgressRing.swift
//  ThawabForGod
//

import SwiftUI

/// How far through something a Recent activity is, as a small ring (Addendum A, T18).
///
/// **A `ProgressView` underneath**, drawn by `RingProgressStyle`, so the element keeps the
/// system's progress semantics; only the drawing is ours. The track is the glass card's secondary
/// ink at `trackOpacity`, the fill `accent` with round caps, starting at twelve o'clock.
///
/// **Not `separator` for the track**, which the plan first named: rendered on the dark glass and
/// material cards it is about 1.05:1 against the card (#2A2724 on roughly the same grey), so the
/// track vanished and a ring at 3 of 34 read as a stray tick. A quarter of `textSecondaryOnGlass`
/// shows the whole circle in both appearances and stays well below the accent arc, which is the
/// part that carries the information (with the count beside it).
///
/// **Clockwise in both reading directions.** A ring is read as a dial, and dials do not mirror —
/// the compass pins left-to-right for the same reason. The leading-edge rule (§3.3) is for bars,
/// which have a start and an end; a ring has a top. So nothing here flips for right-to-left.
///
/// **The count is not inside it.** "١٠ من ٣٤" will not fit inside a ring that stays small
/// without shrinking the digits, and shrinking is what an accessibility size asks us not to do.
/// The caller sets the count beside the ring; the ring's accessibility value is the same words,
/// "10 of 34", rather than a percentage, because the target is the information.
struct ActivityProgressRing: View {
    let value: Int
    let total: Int

    @Environment(LocalizationManager.self) private var l10n

    @ScaledMetric(relativeTo: .subheadline) private var diameter: CGFloat = ActivityProgressRing.baseDiameter
    @ScaledMetric(relativeTo: .subheadline) private var lineWidth: CGFloat = ActivityProgressRing.baseLineWidth

    /// The ring at the default text size. Tokens rather than numbers, scaled with the text.
    nonisolated static let baseDiameter: CGFloat = AppSpacing.xl
    nonisolated static let baseLineWidth: CGFloat = AppSpacing.xs
    /// How much of the secondary ink the empty track is drawn in: enough to see the full circle,
    /// little enough that the track never competes with the arc.
    nonisolated static let trackOpacity: Double = 0.25

    var body: some View {
        ProgressView(value: Self.fraction(value: value, total: total))
            .progressViewStyle(RingProgressStyle(diameter: diameter, lineWidth: lineWidth))
            .accessibilityValue(Self.accessibilityValue(value: value, total: total, l10n: l10n))
    }

    // MARK: The rules, as values

    /// How full the ring is: `value / total`, clamped to `0...1`, and empty when there is no
    /// total. Clamped for the reason `RecentActivity.fraction` is — a corpus rebuild can shorten a
    /// chapter under a stored position.
    nonisolated static func fraction(value: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(max(Double(value) / Double(total), 0), 1)
    }

    /// "10 of 34" / "١٠ من ٣٤": `activity_progress`, in the user's digits. What VoiceOver reads as
    /// the card's value, and the same words the count beside the ring shows.
    static func accessibilityValue(value: Int, total: Int, l10n: LocalizationManager) -> String {
        l10n.string(
            .activityProgress,
            l10n.string(value, grouped: false),
            l10n.string(total, grouped: false)
        )
    }
}

/// The ring's drawing: a full track and an arc over it from twelve o'clock, clockwise.
private struct RingProgressStyle: ProgressViewStyle {
    let diameter: CGFloat
    let lineWidth: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        RingProgressShape(fraction: configuration.fractionCompleted ?? 0, lineWidth: lineWidth)
            .frame(width: diameter, height: diameter)
    }
}

private struct RingProgressShape: View {
    let fraction: Double
    let lineWidth: CGFloat

    @Environment(\.theme) private var theme

    var body: some View {
        let stroke = StrokeStyle(lineWidth: lineWidth, lineCap: .round)

        ZStack {
            Circle()
                .stroke(theme.textSecondaryOnGlass.opacity(ActivityProgressRing.trackOpacity), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(theme.accent, style: stroke)
                // `trim` starts at three o'clock; a quarter turn back puts the start at twelve.
                .rotationEffect(.degrees(-90))
        }
        // Inset by half the stroke so the ring sits inside its frame rather than over its edge.
        .padding(lineWidth / 2)
        // A dial, not a bar: the same clockwise ring in either reading direction.
        .environment(\.layoutDirection, .leftToRight)
    }
}

#if DEBUG
/// The ring at 0, 3 of 34, 10 of 34 and 34 of 34, with its count beside it.
private struct RingSamples: View {
    let l10n: LocalizationManager

    @Environment(\.theme) private var theme

    var body: some View {
        ForEach([0, 3, 10, 34], id: \.self) { value in
            HStack(spacing: AppSpacing.sm) {
                ActivityProgressRing(value: value, total: 34)
                Text(ActivityProgressRing.accessibilityValue(value: value, total: 34, l10n: l10n))
                    .appFont(.footnote, weight: .medium)
                    .monospacedDigit()
                    .foregroundStyle(theme.textSecondaryOnGlass)
            }
        }
    }
}

#Preview("Ring, EN", traits: .fixedLayout(width: 390, height: 260)) {
    HomeComponentPreview { RingSamples(l10n: $0) }
}

#Preview("Ring, AR", traits: .fixedLayout(width: 390, height: 260)) {
    HomeComponentPreview(language: .arabic) { RingSamples(l10n: $0) }
}

#Preview("Ring, AR, dark", traits: .fixedLayout(width: 390, height: 260)) {
    HomeComponentPreview(language: .arabic, scheme: .dark) { RingSamples(l10n: $0) }
}

#Preview("Ring, AX5, AR", traits: .fixedLayout(width: 390, height: 520)) {
    HomeComponentPreview(language: .arabic, typeSize: .accessibility5) { RingSamples(l10n: $0) }
}
#endif
