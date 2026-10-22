//
//  OnboardingFlow.swift
//  ThawabForGod
//

import SwiftUI

/// The navigation rules every layout shares: advance, back, skip and dismiss, the swipe, the
/// arrow keys, the haptic, Reduce Motion, and finishing exactly once.
///
/// **The index is a binding, not `@State`.** The kit kept it in the view; here it belongs to
/// whoever owns the flow — the coordinator, from O3 — for the same reason every navigation path in
/// this app lives on a coordinator: a jump back from the summary page, or a resume after the
/// language relaunch, has to move the flow without reaching into the view tree.
///
/// A layout passes its drawing as `content`, and gets an `OnboardingContext` to draw from.
struct OnboardingFlow<Page: OnboardingFlowPage, Content: View>: View {
    let pages: [Page]
    @Binding var index: Int
    let onFinish: (OnboardingResult) -> Void
    @ViewBuilder let content: (OnboardingContext<Page>) -> Content

    @Environment(\.onboardingConfiguration) private var configuration
    @Environment(\.accessibilityReduceMotion) private var systemReducesMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(LocalizationManager.self) private var l10n
    @State private var didFinish = false
    /// Which stop of a page's camera path is showing. Tagged with its page, so the first frame of
    /// a new page reads stop 0 rather than the stop the previous page had reached.
    @State private var cameraStop = CameraStop(page: 0, index: 0)

    private struct CameraStop: Equatable {
        var page: Int
        var index: Int
    }

    /// What restarts the camera path: a new page, or Reduce Motion changing under it.
    private struct CameraKey: Hashable {
        var page: Int
        var reduceMotion: Bool
    }

    var body: some View {
        if pages.isEmpty {
            // Nothing to show: finish at once rather than trap on `pages[0]`.
            Color.clear.onAppear { finish(.completed) }
        } else {
            let context = makeContext()
            content(context)
                .background { keyboardShortcuts(context) }
                .onboardingSwipe(
                    isEnabled: configuration.allowsSwipe,
                    layoutDirection: layoutDirection,
                    // Swiping past the last page must not quietly complete the flow.
                    forward: { if safeIndex < pages.count - 1 { advance() } },
                    backward: { if safeIndex > 0 { goBack() } }
                )
                .sensoryFeedback(.selection, trigger: index) { _, _ in configuration.hapticsEnabled }
                .accessibilityAction(.escape) { if context.showsBackButton { goBack() } }
                .task(id: CameraKey(page: safeIndex, reduceMotion: reduceMotion)) {
                    await runCameraPath(page: safeIndex)
                }
        }
    }

    // MARK: Camera

    /// The shot the current page's camera is on.
    private var currentShot: OnboardingCameraShot {
        guard !reduceMotion else { return .whole }
        let shots = pages[safeIndex].focus.shots
        let stop = cameraStop.page == safeIndex ? cameraStop.index : 0
        return shots[min(stop, shots.count - 1)]
    }

    /// Walks the page's camera path: hold each stop, then move to the next on the zoom animation.
    /// The last stop stays. Cancelled — and so restarted from stop 0 — when the page changes.
    ///
    /// A task stepping a state value rather than a `keyframeAnimator`: the camera and the spotlight
    /// are two modifiers on two views (the device and the screenshot inside it), and one stop index
    /// in the flow is what keeps them on the same shot. Each step is then an ordinary animated
    /// change, which also leaves the last stop where it is when the path ends.
    private func runCameraPath(page: Int) async {
        let shots = pages[page].focus.shots
        cameraStop = CameraStop(page: page, index: 0)
        guard shots.count > 1, !reduceMotion else { return }
        for next in 1..<shots.count {
            do {
                try await Task.sleep(for: shots[next - 1].hold ?? Self.defaultHold)
            } catch {
                return
            }
            withAnimation(configuration.zoomAnimation) {
                cameraStop = CameraStop(page: page, index: next)
            }
        }
    }

    /// The hold of a stop that names none — only reachable through a focus built by hand.
    private static var defaultHold: Duration { .seconds(1.2) }

    private var reduceMotion: Bool {
        systemReducesMotion || configuration.reducesMotion
    }

    private var animation: Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : configuration.animation
    }

    /// The index the flow can actually draw. Guards against the page list shrinking under a live
    /// flow, and against a stored index (a resume) that no longer exists.
    private var safeIndex: Int {
        min(max(index, 0), pages.count - 1)
    }

    private func makeContext() -> OnboardingContext<Page> {
        let current = safeIndex
        return OnboardingContext(
            pages: pages,
            index: current,
            animation: animation,
            zoomAnimation: reduceMotion ? animation : configuration.zoomAnimation,
            reduceMotion: reduceMotion,
            configuration: configuration,
            advance: advance,
            goBack: goBack,
            skip: { finish(.skipped(pageIndex: current)) },
            shot: currentShot
        )
    }

    private func advance() {
        if safeIndex >= pages.count - 1 {
            finish(.completed)
        } else {
            withAnimation(animation) { index = safeIndex + 1 }
        }
    }

    private func goBack() {
        if safeIndex == 0 {
            if configuration.allowsDismiss { finish(.dismissed) }
        } else {
            withAnimation(animation) { index = safeIndex - 1 }
        }
    }

    /// The callback fires once, however fast the last button is tapped twice.
    private func finish(_ result: OnboardingResult) {
        guard !didFinish else { return }
        didFinish = true
        onFinish(result)
    }

    /// Invisible buttons, so the arrow keys page on an iPad with a keyboard and on the Mac. The
    /// arrows swap in Arabic, where the next page is to the left. Named, because iPadOS lists
    /// keyboard shortcuts by their buttons' labels when ⌘ is held.
    private func keyboardShortcuts(_ context: OnboardingContext<Page>) -> some View {
        let isRTL = layoutDirection == .rightToLeft
        return ZStack {
            Button(l10n.string(.onboardingContinue)) { if !context.isLast { advance() } }
                .keyboardShortcut(isRTL ? .leftArrow : .rightArrow, modifiers: [])
            Button(l10n.string(.onboardingBack)) { if !context.isFirst { goBack() } }
                .keyboardShortcut(isRTL ? .rightArrow : .leftArrow, modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
