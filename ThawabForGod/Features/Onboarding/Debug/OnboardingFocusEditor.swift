//
//  OnboardingFocusEditor.swift
//  ThawabForGod
//

#if DEBUG
import SwiftUI

/// A developer screen for tuning a page's camera without guessing numbers (plan §3.3).
///
/// Launch with `-onboardingFocusEditor <screenshot> -onboardingDevice phone|pad|mac`. The
/// screenshot is drawn in that device's mockup; drag a rectangle over it, press **Play** and the
/// real camera frames it, then **Copy** puts the `.rect(…)` literal on the pasteboard for
/// `OnboardingCatalog+Noor.swift`.
///
/// The camera here moves the screenshot inside the screen on every device, where the iPhone and
/// Mac layouts move the whole device. The two frame the same rectangle the same way — the clamp
/// keeps the screen filling the frame either way — and only the bezel differs.
///
/// Developer-facing, so its words are `Text(verbatim:)` and are not localized.
struct OnboardingFocusEditor: View {
    let screenshotName: String
    let device: OnboardingDevice

    @State private var rect: UnitRect?
    @State private var dragOrigin: UnitPosition?
    @State private var padding = 0.04
    @State private var spotlight = false
    @State private var isPlaying = false
    @State private var didCopy = false

    @Environment(\.theme) private var theme
    @Environment(\.onboardingConfiguration) private var configuration

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            Text(verbatim: "Focus editor — \(screenshotName)")
                .appFont(.headline, weight: .semibold)
                .foregroundStyle(theme.textPrimary)

            mockup
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, AppSpacing.xl)

            controls
        }
        .padding(.vertical, AppSpacing.lg)
        .background(theme.background)
    }

    // MARK: Mockup

    @ViewBuilder
    private var mockup: some View {
        switch device {
        case .mac:
            MacBookFrame { screen }
        case .phone, .pad:
            OnboardingDeviceFrame(device: device) { screen }
        }
    }

    private var shot: OnboardingCameraShot {
        guard let rect else { return .whole }
        return OnboardingCameraShot(rect: rect, padding: padding, spotlight: spotlight)
    }

    private var screen: some View {
        GeometryReader { proxy in
            Image(screenshotName, bundle: .main)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
                .onboardingSpotlight(isPlaying ? shot : .whole, reduceMotion: false)
                .overlay(alignment: .topLeading) {
                    if let rect, !isPlaying {
                        Rectangle()
                            .strokeBorder(theme.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            .frame(width: rect.w * proxy.size.width, height: rect.h * proxy.size.height)
                            .offset(x: rect.x * proxy.size.width, y: rect.y * proxy.size.height)
                    }
                }
                .contentShape(Rectangle())
                .gesture(drawGesture(in: proxy.size), isEnabled: !isPlaying)
                .onboardingCamera(
                    isPlaying ? shot : .whole,
                    maxScale: configuration.maxZoomScale,
                    animation: configuration.zoomAnimation
                )
                .clipped()
        }
        // Screenshot coordinates are absolute; the drag must not be mirrored in Arabic.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func drawGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragOrigin ?? unit(value.startLocation, in: size)
                dragOrigin = start
                let end = unit(value.location, in: size)
                rect = UnitRect(
                    x: min(start.x, end.x),
                    y: min(start.y, end.y),
                    w: abs(end.x - start.x),
                    h: abs(end.y - start.y)
                )
                didCopy = false
            }
            .onEnded { _ in dragOrigin = nil }
    }

    private func unit(_ point: CGPoint, in size: CGSize) -> UnitPosition {
        UnitPosition(
            x: min(max(point.x / max(size.width, 1), 0), 1),
            y: min(max(point.y / max(size.height, 1), 0), 1)
        )
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: AppSpacing.md) {
            Text(verbatim: literal ?? "Drag a rectangle over the screenshot.")
                .appFont(.footnote)
                .monospaced()
                .foregroundStyle(theme.textSecondary)
                .textSelection(.enabled)
                .multilineTextAlignment(.center)

            HStack(spacing: AppSpacing.lg) {
                Toggle(isOn: $spotlight) { Text(verbatim: "Spotlight") }
                    .fixedSize()
                Stepper(value: $padding, in: 0...0.2, step: 0.01) {
                    Text(verbatim: "Padding \(Self.format(padding))")
                        .monospacedDigit()
                }
                .fixedSize()
            }

            HStack(spacing: AppSpacing.md) {
                Button {
                    withAnimation { isPlaying.toggle() }
                } label: {
                    Text(verbatim: isPlaying ? "Edit" : "Play")
                }
                .disabled(rect == nil)

                Button {
                    rect = nil
                    isPlaying = false
                    didCopy = false
                } label: {
                    Text(verbatim: "Clear")
                }

                Button {
                    guard let literal else { return }
                    Pasteboard.copy(literal)
                    didCopy = true
                } label: {
                    Text(verbatim: didCopy ? "Copied" : "Copy")
                }
                .disabled(rect == nil)
                .keyboardShortcut("c", modifiers: [.command, .shift])
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, AppSpacing.lg)
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The focus as a Swift literal, ready to paste into the catalog. Arguments that equal their
    /// defaults are left out, so the literal reads like a hand-written one.
    private var literal: String? {
        guard let rect else { return nil }
        let base = "UnitRect(x: \(Self.format(rect.x)), y: \(Self.format(rect.y)), "
            + "w: \(Self.format(rect.w)), h: \(Self.format(rect.h)))"
        var arguments = [base]
        if abs(padding - 0.04) > 0.0001 { arguments.append("padding: \(Self.format(padding))") }
        if spotlight { arguments.append("spotlight: true") }
        return ".rect(\(arguments.joined(separator: ", ")))"
    }

    /// Three decimals in ASCII digits, whatever the app's number system: this is Swift source.
    private static func format(_ value: Double) -> String {
        String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}

#Preview("Focus editor", traits: .fixedLayout(width: 402, height: 874)) {
    OnboardingFocusEditor(screenshotName: "Onboarding/Preview/phone-home", device: .phone)
}
#endif
