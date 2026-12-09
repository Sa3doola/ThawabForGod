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

    /// The strongest wash over the page, in both appearances and every accent: body and secondary
    /// text at WCAG AA (4.5:1), and the accent glyph at 3:1 (non-text, 1.4.11).
    ///
    /// Composited over `background` because that is what the material path draws on; the glass
    /// path cannot be computed and is checked on the rendered previews instead.
    @Test(arguments: AccentPalette.allCases, [ColorScheme.light, .dark])
    func theStrongestTintKeepsTextLegible(palette: AccentPalette, scheme: ColorScheme) {
        let theme = Theme(accent: palette)
        let ground = Self.over(theme.accent.opacity(AppGlassTint.strong.opacity), theme.background, scheme: scheme)

        #expect(Self.ratio(theme.textPrimary, on: ground, scheme: scheme) >= 4.5, "textPrimary, \(palette), \(scheme)")
        #expect(Self.ratio(theme.accent, on: ground, scheme: scheme) >= 3, "accent glyph, \(palette), \(scheme)")

        let secondary = Self.ratio(theme.textSecondary, on: ground, scheme: scheme)
        if scheme == .light {
            // Light `TextSecondary` (#7A7168) is already 4.48:1 on the bare page (#FBF7F1), so no
            // step of wash can meet 4.5 — and the strongest takes it to about 3.9. The fix is the
            // token, which is the owner's call. Recorded rather than relaxed, so the suite goes red
            // ("known issue not recorded") the day the token is fixed.
            withKnownIssue("light TextSecondary is under 4.5:1 on the page itself") {
                #expect(secondary >= 4.5, "textSecondary, \(palette), \(scheme)")
            }
        } else {
            #expect(secondary >= 4.5, "textSecondary, \(palette), \(scheme)")
        }
    }

    /// The finding behind the known issue above, pinned on its own: the token itself, with no
    /// tint, sits just under AA in light mode — and the tint costs it no more than the steps allow.
    @Test(arguments: AccentPalette.allCases)
    func lightSecondaryTextIsJustUnderAAOnThePageItself(palette: AccentPalette) {
        let theme = Theme(accent: palette)
        let page = Self.over(theme.background, theme.background, scheme: .light)
        let tinted = Self.over(theme.accent.opacity(AppGlassTint.strong.opacity), theme.background, scheme: .light)

        let bare = Self.ratio(theme.textSecondary, on: page, scheme: .light)
        #expect(bare > 4.4 && bare < 4.5, "the bare-page ratio moved (\(bare)); revisit the known issue")
        #expect(Self.ratio(theme.textSecondary, on: tinted, scheme: .light) >= 3.8, "the strongest wash costs secondary text too much")
    }

    // MARK: WCAG helpers, local as in ReaderContrastTests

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
