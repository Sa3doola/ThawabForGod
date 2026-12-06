# O3: domain, catalog and flow

Follow `_common.md`. Plan: §1 (D1, D2, D5, D7, D8), §3.1, §3.4.

| Task | What |
|---|---|
| **O3.1** | Domain: `OnboardingPhase` (.settings, .permissions, .features), `OnboardingPageKind` (.welcome, .languageFormat, .theme, .location, .notifications, .loginItem, .feature(FeaturePage), .widgets, .ready), `OnboardingPage` (id, phase, kind, platforms, since), `OnboardingPlatform`, `OnboardingCatalog` protocol with `pages(for:seenVersion:)` (full run vs What's New = only `.features` pages with `since > seenVersion`). `OfflineCity` with Cairo, Alexandria, Makkah, Madinah, Riyadh (verified coordinates, `L10nKey` names, region preselection: EG → Cairo, SA → Makkah, otherwise none). |
| **O3.2** | `OnboardingDraft`: optional fields (numberSystem, clockFormat, appearance, accent, appIcon, coordinates + city id, method, madhab, reminder prayers, launchAtLogin) and `touched: Set<Field>`. Extend `OnboardingState` with draft + current page id. Keep `PermissionOutcome` as is. |
| **O3.3** | Persistence: `SettingsKey.onboardingSeenVersion` (double) and `onboardingResumePage` (string, documented as a cache like `lastKnownLatitude`). Repository: one-time migration `onboardingCompleted == true` → version 1. `CompleteOnboardingUseCase` writes **only touched fields**, each through its owner (`ThemeManager`, `LocalizationManager`, `ReminderPreferences`, `AppIconSwitching`, `LaunchAtLoginServicing`, calculation keys), clears the resume page, and writes the version **last**. |
| **O3.4** | `AppRouter` takes an `OnboardingRouteDecision` (.full, .whatsNew(from:), .none). `OnboardingCoordinator` gains `jump(to:)` and resume. `OnboardingViewModel` drives `OnboardingFlow` from the catalog. `OnboardingCatalog+Noor.swift` with the page list for iPhone, iPad and Mac (feature pages may use the preview screenshots and `.none` focus for now). |
| **O3.5** | Re-host today's steps inside the new flow with the kit layouts so the app keeps working end to end: welcome, location (keep manual coordinates + add the city list), notifications, method. TipKit donation kept. Old `OnboardingContainerView` stays until O8 but is no longer routed. |
| **O3.6** | Unit tests: catalog filtering per platform and `since`; draft `touched`; use case writes nothing when nothing is touched, each touched field lands in its key, version is written last; bool → version migration; resume set/cleared; skipped ≠ denied; city preselection. |

Done when: a fresh install goes Welcome → … → Home on iPhone, iPad and Mac with the new layouts; tests green. Stop after O3.6.
