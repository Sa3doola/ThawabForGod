# O6: phase ② Permissions

Follow `_common.md`. Plan: §2 "Phase ② Permissions", D3, D7. Precondition: Saad has imported the screenshots (O5). If `Assets.xcassets/Onboarding/home.imageset` is missing, stop and say so.

| Task | What |
|---|---|
| **O6.1** | **Location**: frame shows the `home` screenshot with `.stops`: next-prayer card → then a second screenshot `prayerTimes` focused on the list (cross-fade under the blur-pulse). Tune the rects with the focus editor and put them in the catalog. *Allow* → existing `LocationService`; on success a chip with the resolved city (offline reverse lookup = nearest `OfflineCity` within 50 km, else formatted coordinates via `LocalizationManager`) lands on the card. Denied/skipped → city picker (5 cities + *Other* → today's coordinate form). Then method + madhab rows (region preselection as today). |
| **O6.2** | **Notifications**: `remindersSettings` screenshot with spotlight on the per-prayer toggles. A banner styled like `NoorNotificationContent` drops in with the *next* prayer's name and time from the draft location/method. Per-prayer toggles (draft `ReminderPreferences`), then *Allow* → existing `NotificationService`. Denied: honest "turn on later in Settings" copy. |
| **O6.3** | **Open at login** (macOS only, `#if os(macOS)`): `menuBar` screenshot, `.corner` focus on the top-trailing area + spotlight on Noor's item; toggle through `LaunchAtLoginServicing`; written only if touched. On Mac, phases ① and ② run **inside the main window** (D6), centred, max width as today. |
| **O6.4** | Strings (`l10n-porter`), VoiceOver, unit tests (city lookup, banner content from draft), UI tests (`ui-test-writer`): grant / deny / skip each reach phase ③; picking Riyadh writes Riyadh's coordinates. Use the existing permission doubles / launch arguments rather than real system prompts. |

Done when: all three paths work on iPhone, iPad and Mac; tests green. Stop after O6.4.
