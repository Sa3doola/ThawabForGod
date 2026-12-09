//
//  AppGlass.swift
//  ThawabForGod
//

import SwiftUI

/// How a glass surface is drawn on this device, for this reader.
///
/// **Three renderings, one choice** (Home redesign, Addendum A, T19). Liquid Glass exists from
/// iOS 26 and macOS 26; before that the nearest thing is a material; and a reader who has asked
/// for less transparency — or for more contrast, which is the same request from another angle —
/// gets the ordinary card. The choice is a pure function of three facts so it can be tested
/// without a view, and so no view anywhere asks `#available` about glass for itself.
nonisolated enum AppGlassRendering: Equatable, Sendable {
    /// `glassEffect`, tinted with the accent at the surface's step.
    case glass
    /// `.ultraThinMaterial`, the same tint over it, and the separator hairline.
    case material
    /// Exactly `appCard()`: the surface, the hairline, no tint.
    case solid

    /// - Parameters:
    ///   - isGlassAvailable: whether the OS draws Liquid Glass at all.
    ///   - reduceTransparency: Settings → Accessibility → Reduce Transparency.
    ///   - increasedContrast: Increase Contrast, read as `colorSchemeContrast == .increased`.
    ///
    /// Either accessibility setting wins over the OS: a material is translucent too, so falling
    /// back to it would ignore the request rather than honour it.
    static func resolve(
        isGlassAvailable: Bool,
        reduceTransparency: Bool,
        increasedContrast: Bool
    ) -> AppGlassRendering {
        if reduceTransparency || increasedContrast { return .solid }
        return isGlassAvailable ? .glass : .material
    }

    /// Whether this OS can draw Liquid Glass. A property rather than an inline check so the
    /// modifier and `AppGlassGroup` agree by construction.
    static var isGlassAvailable: Bool {
        if #available(iOS 26, macOS 26, *) { true } else { false }
    }
}

#if DEBUG
extension EnvironmentValues {
    /// Forces a rendering, for previews. A 26 canvas never takes the fallbacks on its own, so the
    /// material and solid paths could not otherwise be looked at. DEBUG only: no shipping code
    /// may choose a rendering over the reader's settings.
    @Entry var appGlassRenderingOverride: AppGlassRendering? = nil
}
#endif

extension View {
    /// A glass surface: a continuous rounded rectangle, washed with the accent at `tint`.
    ///
    /// **Every glass surface in the app goes through here** (D7). Glass in the content layer is a
    /// decision the owner took knowingly — Home's page is flat, so the glass has little to
    /// refract — and this is the one line to change if it is taken back: make the body return
    /// `appCard(radius:)` and every caller is a card again.
    ///
    /// Press feedback is not the surface's job. The glass is never `.interactive()`; a tappable
    /// surface carries `HomeCardButtonStyle` like any card, so all three renderings press alike.
    /// A caller that draws several glass shapes next to each other wraps them in `AppGlassGroup`.
    func appGlass(tint: AppGlassTint = .none, radius: CGFloat = AppRadius.lg) -> some View {
        modifier(AppGlassModifier(tint: tint, radius: radius))
    }
}

private struct AppGlassModifier: ViewModifier {
    let tint: AppGlassTint
    let radius: CGFloat

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    #if DEBUG
    @Environment(\.appGlassRenderingOverride) private var override
    #endif

    private var rendering: AppGlassRendering {
        #if DEBUG
        if let override { return override }
        #endif
        return AppGlassRendering.resolve(
            isGlassAvailable: AppGlassRendering.isGlassAvailable,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }

    /// The wash, or `nil` at `.none` — glass tinted with a clear colour is still a tint pass.
    private var wash: Color? {
        tint == .none ? nil : theme.accent.opacity(tint.opacity)
    }

    func body(content: Content) -> some View {
        switch rendering {
        case .glass:
            if #available(iOS 26, macOS 26, *) {
                content.glassEffect(.regular.tint(wash), in: shape)
            } else {
                // Only reachable through the DEBUG override on an older OS.
                content.appCard(radius: radius)
            }

        case .material:
            content
                .background { shape.fill(wash ?? .clear) }
                .background(.ultraThinMaterial, in: shape)
                // A material on a flat page has no edge of its own — the AppCard argument.
                .overlay { shape.strokeBorder(theme.separator) }

        case .solid:
            // No tint: on an opaque surface the wash would be a new colour, not a tint.
            content.appCard(radius: radius)
        }
    }
}

/// Several glass surfaces drawn as one: a `GlassEffectContainer` on the glass path, and the
/// content unchanged on the other two.
///
/// Glass samples what is behind it, and two glass shapes in different containers cannot sample
/// each other, so eight tiles drawn separately are eight effects that disagree at their edges.
/// Inside one container the system composites them together. `spacing` should be the layout's
/// own gap between the shapes.
struct AppGlassGroup<Content: View>: View {
    private let spacing: CGFloat?
    private let content: Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    #if DEBUG
    @Environment(\.appGlassRenderingOverride) private var override
    #endif

    init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    private var rendering: AppGlassRendering {
        #if DEBUG
        if let override { return override }
        #endif
        return AppGlassRendering.resolve(
            isGlassAvailable: AppGlassRendering.isGlassAvailable,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    var body: some View {
        if rendering == .glass {
            if #available(iOS 26, macOS 26, *) {
                GlassEffectContainer(spacing: spacing) { content }
            } else {
                content
            }
        } else {
            content
        }
    }
}

#if DEBUG
/// One card per tint step in a given rendering.
private struct AppGlassSamples: View {
    let rendering: AppGlassRendering

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            ForEach(AppGlassTint.allCases, id: \.self) { tint in
                HStack(spacing: AppSpacing.md) {
                    Image(systemName: "sun.horizon")
                        .appFont(.title3, weight: .medium)
                        .foregroundStyle(theme.accent)
                    VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                        Text(verbatim: "\(tint)")
                            .appFont(.subheadline, weight: .semibold)
                            .foregroundStyle(theme.textPrimary)
                        Text(verbatim: "\(rendering)")
                            .appFont(.footnote)
                            .foregroundStyle(theme.textSecondaryOnGlass)
                    }
                    Spacer(minLength: 0)
                }
                .padding(AppSpacing.lg)
                .appGlass(tint: tint)
            }
        }
        .padding(AppSpacing.lg)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(theme.background)
        .environment(\.appGlassRenderingOverride, rendering)
    }
}

#Preview("Glass, light", traits: .fixedLayout(width: 390, height: 420)) {
    AppGlassSamples(rendering: .glass)
}

#Preview("Glass, dark", traits: .fixedLayout(width: 390, height: 420)) {
    AppGlassSamples(rendering: .glass).preferredColorScheme(.dark)
}

#Preview("Material, light", traits: .fixedLayout(width: 390, height: 420)) {
    AppGlassSamples(rendering: .material)
}

#Preview("Material, dark", traits: .fixedLayout(width: 390, height: 420)) {
    AppGlassSamples(rendering: .material).preferredColorScheme(.dark)
}

#Preview("Solid, light", traits: .fixedLayout(width: 390, height: 420)) {
    AppGlassSamples(rendering: .solid)
}

#Preview("Solid, dark", traits: .fixedLayout(width: 390, height: 420)) {
    AppGlassSamples(rendering: .solid).preferredColorScheme(.dark)
}

#Preview("Reduce Transparency", traits: .fixedLayout(width: 390, height: 420)) {
    // `\.accessibilityReduceTransparency` is read-only, so the resolver is asked what that reader
    // gets and the samples are drawn in it — the live path asks the same resolver.
    AppGlassSamples(rendering: .resolve(isGlassAvailable: true, reduceTransparency: true, increasedContrast: false))
}
#endif
