//
//  AppGlassTests.swift
//  ThawabForGodTests
//

import Foundation
import SwiftUI // Color, ColorScheme, EnvironmentValues; MEMBER_IMPORT_VISIBILITY means no re-export
import Testing
@testable import ThawabForGod

/// The glass surface's two rules (Home redesign, Addendum A, T19): which of the three renderings a
/// reader gets, and that the strongest tint still leaves text legible on it.
@MainActor
struct AppGlassTests {

    // MARK: Rendering

    @Test func glassWhereTheSystemDrawsItAndNothingIsAskedOtherwise() {
        #expect(AppGlassRendering.resolve(isGlassAvailable: true, reduceTransparency: false, increasedContrast: false) == .glass)
    }

    @Test func materialBeforeGlassExists() {
        #expect(AppGlassRendering.resolve(isGlassAvailable: false, reduceTransparency: false, increasedContrast: false) == .material)
    }

    /// Either accessibility request gets the solid card, on every OS — a material is translucent
    /// too, so falling back to it would ignore the request.
    @Test(arguments: [true, false], [(true, false), (false, true), (true, true)])
    func anAccessibilityRequestIsAlwaysSolid(isGlassAvailable: Bool, request: (Bool, Bool)) {
        #expect(
            AppGlassRendering.resolve(
                isGlassAvailable: isGlassAvailable,
                reduceTransparency: request.0,
                increasedContrast: request.1
            ) == .solid
        )
    }

    // MARK: Tint steps

    @Test func theStepsRiseFromNothing() {
        let opacities = AppGlassTint.allCases.map(\.opacity)
        #expect(opacities.first == 0)
        #expect(opacities == opacities.sorted())
        #expect(Set(opacities).count == opacities.count, "two steps that look the same are one step")
    }

    // MARK: Contrast

    /// The strongest wash, in both appearances and every accent: body text and the secondary ink
    /// glass surfaces use at WCAG AA (4.5:1), and the accent glyph at 3:1 (non-text, 1.4.11).
    ///
    /// Composited over both opaque grounds a glass card can sit nearest to — the page
    /// (`background`, what the material path draws on) and `surface` (the solid fallback, and the
    /// lighter of the two in dark mode, so the harder ground for light ink). The glass path cannot
    /// be computed and is checked on the rendered previews instead.
    @Test(arguments: AccentPalette.allCases, [ColorScheme.light, .dark])
    func theStrongestTintKeepsTextLegible(palette: AccentPalette, scheme: ColorScheme) {
        let theme = Theme(accent: palette)
        for ground in [theme.background, theme.surface] {
            let tinted = Self.over(theme.accent.opacity(AppGlassTint.strong.opacity), ground, scheme: scheme)

            #expect(Self.ratio(theme.textPrimary, on: tinted, scheme: scheme) >= 4.5, "textPrimary, \(palette), \(scheme)")
            #expect(Self.ratio(theme.textSecondaryOnGlass, on: tinted, scheme: scheme) >= 4.5, "textSecondaryOnGlass, \(palette), \(scheme)")
            #expect(Self.ratio(theme.accent, on: tinted, scheme: scheme) >= 3, "accent glyph, \(palette), \(scheme)")
        }
    }

    /// Why the glass ink exists: light `TextSecondary` (#7A7168) is 4.48:1 on the bare page, so no
    /// wash can leave it at AA. The glass ink is the darker of the two in light mode; the
    /// app-wide token is deliberately left as it is.
    @Test func theGlassInkIsDarkerThanTextSecondaryInLight() {
        let theme = Theme.fallback
        let page = Self.over(theme.background, theme.background, scheme: .light)
        let tinted = Self.over(theme.accent.opacity(AppGlassTint.strong.opacity), theme.background, scheme: .light)

        #expect(Self.ratio(theme.textSecondary, on: page, scheme: .light) < 4.5, "TextSecondary now meets AA on the page; the glass ink may be redundant")
        #expect(Self.ratio(theme.textSecondaryOnGlass, on: tinted, scheme: .light) > Self.ratio(theme.textSecondary, on: tinted, scheme: .light))
    }

    /// The model above composites a flat wash; real glass does more. Dark Liquid Glass lifts its
    /// ground, which the model cannot see, so these are the card grounds **measured** on the
    /// rendered §8.3 previews (iPhone 18 Pro, iOS 27, the default amber accent): the darkest
    /// light-mode and the lightest dark-mode pixel behind secondary text, glass and material, on
    /// the strongest tile (REVIEW-A finding 1). Re-measure if the tints or the OS move.
    @Test(arguments: [
        (ColorScheme.light, 0xEDE3DA), // material, strong tile
        (.light, 0xF5EDDF),            // glass, strong tile
        (.dark, 0x3E362D),             // glass, strong tile — the hardest ground measured
        (.dark, 0x393028),             // material, strong tile
    ])
    func theGlassInkMeetsAAOnTheRenderedGrounds(scheme: ColorScheme, hex: Int) {
        let ground = Self.over(Self.color(hex), Self.color(hex), scheme: scheme)
        let ratio = Self.ratio(Theme.fallback.textSecondaryOnGlass, on: ground, scheme: scheme)
        #expect(ratio >= 4.5, "textSecondaryOnGlass on #\(String(hex, radix: 16)), \(scheme): \(ratio)")
    }

    /// On the day ramp there is no glass, so the two inks are the same ink.
    @Test func onTheRampTheGlassInkIsTheRampsSecondaryInk() {
        let ramp = Theme.fallback.onDayRamp
        #expect(ramp.textSecondaryOnGlass == ramp.textSecondary)
    }

    // MARK: WCAG helpers, local as in ReaderContrastTests

    private static func color(_ hex: Int) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    private static func components(_ color: Color, scheme: ColorScheme) -> (r: Double, g: Double, b: Double, a: Double) {
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let resolved = color.resolve(in: environment)
        return (Double(resolved.linearRed), Double(resolved.linearGreen), Double(resolved.linearBlue), Double(resolved.opacity))
    }

    private static func luminance(_ c: (r: Double, g: Double, b: Double)) -> Double {
        0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }

    /// `color` over the opaque `background`, blended in gamma-encoded sRGB as Core Graphics draws
    /// it, returned as linear components.
    private static func over(_ color: Color, _ background: Color, scheme: ColorScheme) -> (r: Double, g: Double, b: Double) {
        let f = components(color, scheme: scheme), b = components(background, scheme: scheme)
        func blend(_ x: Double, _ y: Double) -> Double { linear(encoded(x) * f.a + encoded(y) * (1 - f.a)) }
        return (blend(f.r, b.r), blend(f.g, b.g), blend(f.b, b.b))
    }

    private static func encoded(_ c: Double) -> Double { c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055 }
    private static func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }

    private static func ratio(_ foreground: Color, on background: (r: Double, g: Double, b: Double), scheme: ColorScheme) -> Double {
        let f = components(foreground, scheme: scheme)
        let lf = luminance((f.r, f.g, f.b)), lb = luminance(background)
        return (max(lf, lb) + 0.05) / (min(lf, lb) + 0.05)
    }
}
