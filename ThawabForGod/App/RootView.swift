//
//  RootView.swift
//  ThawabForGod
//

import SwiftUI

/// The app's first branch: onboarding, or the main interface.
///
/// A `switch` over the router's destination — no `AnyView`, and no conditional modifier that
/// would leave both branches half-alive. What the main interface *looks* like — a tab bar or a
/// sidebar, depending on how wide the window is — is `MainInterfaceView`'s business, and this
/// view stays about the branch.
///
/// It is also where launch, the foreground and a language change ask `PrayerTimesRefresher` to
/// refill the reminders, reload the widgets and (iOS) book the next background top-up, because
/// the composition root is the only layer entitled to know those go stale together. The triggers
/// hang off the `.home` branch on purpose: reminders are meaningless until onboarding has
/// produced a position and a calculation method. A change made in the Prayer Settings sheet asks
/// the refresher itself, through `ApplyPrayerSettingsUseCase`, so it needs no trigger here.
///
/// It is also where links from outside the app land, for the same reason: a `noor://` URL, a
/// quick action and a Dock menu item all name a section, and the composition root is the only
/// layer entitled to move between them. Both arrive on the `.home` branch only — a link during
/// onboarding is dropped rather than queued, because there is no interface yet for it to open.
struct RootView: View {
    let container: AppContainer

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        #if DEBUG
        // `-onboardingFocusEditor <screenshot>`: a developer screen in place of the app, for
        // tuning onboarding's camera targets. Compiled out of Release.
        if let screenshot = OnboardingLaunchOptions.current.focusEditorScreenshot {
            OnboardingFocusEditor(
                screenshotName: screenshot,
                device: OnboardingLaunchOptions.current.device ?? .current
            )
        } else {
            destination
        }
        #else
        destination
        #endif
    }

    @ViewBuilder
    private var destination: some View {
        switch container.router.destination {
        case .onboarding:
            OnboardingView(
                viewModel: container.onboardingViewModel,
                coordinator: container.onboardingCoordinator
            )

        case .home:
            MainInterfaceView(container: container)
            // Runs once when this branch appears — which covers both launching into Home and
            // arriving from the last step of onboarding — and again when the language changes,
            // because notification text is resolved when a reminder is scheduled (PLAN §3.3).
            .task(id: container.localizationManager.language) {
                await container.prayerTimesRefresher.refresh()
            }
            // Temporary, and removed with T13: the old Calculation and Reminders screens still
            // write through `CalculationSettings` and `ReminderPreferences` directly, outside the
            // apply pipeline, so their changes are caught here. An apply also changes this key,
            // which costs at most one coalesced extra run.
            .onChange(of: legacySettingsKey) { _, _ in
                Task { await container.prayerTimesRefresher.refresh() }
            }
            // And on every return to the foreground, which is what keeps the window from running
            // dry between launches.
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                Task { await container.prayerTimesRefresher.refresh() }
                // A new day means a new ayah of the day for the Quran widgets.
                Task { await container.quranWidgetPublisher.publish() }
            }
            // At launch, and when the enabled translations change.
            .task(id: container.quranReaderSettings.enabledTranslations) {
                await container.quranWidgetPublisher.publish()
            }
            #if DEBUG
            // `-onboardingOpen` / `-onboardingSettingsRoute`: a screenshot run's way to a screen.
            .task {
                let options = OnboardingLaunchOptions.current
                if let link = options.openLink { container.open(link) }
                if let route = options.settingsRoute {
                    container.open(.settings)
                    container.settingsCoordinator.show(route)
                }
            }
            #endif
            // Widget taps and `noor://` URLs. SwiftUI delivers these straight to the view tree
            // on both platforms, so no delegate is involved — a URL that names nothing this
            // build understands decodes to `nil` and is ignored.
            .onOpenURL { url in
                guard let link = DeepLink(url: url) else { return }
                container.open(link)
            }
            // Quick actions, which do not come through `onOpenURL`. `initial: true` is what
            // covers the cold-launch case: the scene delegate posts the link before this view
            // has a body, so there is no *change* to observe — only a value already waiting.
            .onChange(of: container.deepLinks.pending, initial: true) { _, _ in
                guard let link = container.deepLinks.consume() else { return }
                container.open(link)
            }
            #if os(iOS)
            // Registered on the way in and again on the way out. The system stores the finished
            // titles, so this has to run at least once per launch to be right in the language
            // the process is actually running in.
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase == .active || phase == .background else { return }
                QuickActionsService(localization: container.localizationManager).register()
            }
            #endif
        }
    }

    /// What the two pre-sheet Settings screens can change. Removed with them in T13.
    private var legacySettingsKey: ReminderRefreshKey {
        ReminderRefreshKey(
            config: container.calculationSettings().config,
            enabledPrayers: container.reminderPreferences.enabledPrayers
        )
    }
}

/// `Equatable` rather than `Hashable` because that is all `task(id:)` asks for.
private struct ReminderRefreshKey: Equatable {
    let config: CalculationConfig
    let enabledPrayers: Set<Prayer>
}
