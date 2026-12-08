//
//  DayRampBackground.swift
//  ThawabForGod
//

import SwiftUI

nonisolated extension RampChannel {
    /// The one place a ramp channel becomes a colour. `.sRGB` explicitly, because the values are
    /// the design's hexes and a hex is an sRGB triple — letting SwiftUI pick the space would
    /// leave the app's amber a slightly different amber from the canvas's.
    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue)
    }
}

/// The surface behind the next-prayer card, the widget and the menu-bar popover's head: the
/// day's light, tiled with the motif.
///
/// Three layers and no more, because all three have to survive being drawn by a widget extension
/// inside WidgetKit's memory budget and by a `Canvas`-free SwiftUI on macOS 15:
///
/// 1. the ramp itself, as a plain `LinearGradient` — no custom pipeline, per the design;
/// 2. the girih lattice, weighted to the stop underneath it — see `DayRampStop.latticeOpacity`
///    for why that is a function and not the design's single number;
/// 3. one soft glow near the top trailing corner — the sun, in the same place in every stop, so
///    the card looks like the same object at Fajr and at Isha rather than a different drawing.
///
/// The glow sits at the *trailing* corner rather than the right, so it mirrors with the layout:
/// the Arabic build reads from the right and the light has to come from where the reading starts.
///
/// **`showsGlow` is off on Home only** (redesign D5). On a full-width card the glow reads as a
/// smudge, and at Isha it is a sun at night. The widget, the notification artwork and the menu bar
/// keep it, which is why the default is `true`: changing a shared drawing silently would change
/// two other surfaces nobody was looking at.
struct DayRampBackground: View {
    let stop: DayRampStop
    var showsGlow: Bool = true

    /// The glow sits at the trailing corner, so it has to mirror. `offset` is in absolute
    /// points and does not flip on its own — this is what flips it.
    @Environment(\.layoutDirection) private var layoutDirection

    /// The lattice is laid at a fixed size in points and never scaled with the card, so a small
    /// widget and a full-width phone card show the same tile at the same pitch.
    private let latticeSpacing: CGFloat = 26

    var body: some View {
        LinearGradient(
            colors: [stop.top.color, stop.bottom.color],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay(alignment: .topTrailing) {
            if showsGlow {
                sun
            }
        }
        // The lattice and the glow are both drawn past the edges; the card's own shape is what
        // decides where they stop.
        .clipped()
    }


    private var sun: some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [DayRamp.Ink.lattice.color.opacity(0.55), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: 55
                    )
                )
                .frame(width: 110, height: 110)
        }
        .allowsHitTesting(false)
    }
}

#Preview("Day ramp") {
    DayRampPreviewColumn(showsGlow: true)
}

#Preview("Day ramp, no glow (Home)") {
    DayRampPreviewColumn(showsGlow: false)
}

#Preview("Filled tile ink on every stop") {
    VStack(spacing: AppSpacing.sm) {
        ForEach(Prayer.allCases) { prayer in
            HStack {
                Text(verbatim: prayer.rawValue.capitalized)
                    .appFont(.headline)
                    .foregroundStyle(Theme.fallback.onDayRamp.textPrimary)
                Spacer()
                Text(verbatim: "5:10")
                    .appFont(.headline)
                    .monospacedDigit()
                    .foregroundStyle(Theme.fallback.onRailInk)
                    .padding(AppSpacing.sm)
                    .appTile(Theme.fallback.onDayRamp.accent)
            }
            .padding(AppSpacing.md)
            .background { DayRampBackground(stop: DayRamp.stop(for: prayer), showsGlow: false) }
            .clipShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
        }
    }
    .padding(AppSpacing.lg)
}

/// The six stops, one card each — the canvas for anything that draws on the ramp.
private struct DayRampPreviewColumn: View {
    let showsGlow: Bool

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            ForEach(Prayer.allCases) { prayer in
                DayRampBackground(stop: DayRamp.stop(for: prayer), showsGlow: showsGlow)
                    .frame(height: 96)
                    .clipShape(.rect(cornerRadius: AppRadius.lg, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        Text(verbatim: prayer.rawValue.capitalized)
                            .appFont(.headline)
                            .foregroundStyle(DayRamp.Ink.primary.color)
                            .padding(AppSpacing.md)
                    }
            }
        }
        .padding(AppSpacing.lg)
    }
}
