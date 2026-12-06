# O4: phase ① Settings (live previews)

Follow `_common.md`. Plan: §2 "Phase ① Settings", D3, D4, §3.5.

| Task | What |
|---|---|
| **O4.1** | `Live/LiveHomeMini`: the real `NextPrayerCard`, today's prayer list and Hijri date, fed by an in-memory preview container (`InMemorySettingsStore`, fixed sample coordinates, the injected clock) and a **draft** `ThemeManager`/`LocalizationManager` built from `OnboardingDraft`. Rendered at the device's point size and scaled into the frame. Nothing is persisted. |
| **O4.2** | **Language & format** step: two language cards (current one checked). Tapping the other: the mini Home previews the mirrored direction, then a sheet explains the relaunch; *Open Settings* saves `onboardingResumePage` and opens `UIApplication.openSettingsURLString` (iOS). On macOS show the System Settings → General → Language & Region → Applications path instead. Digits (`NumberSystem`) and clock (`ClockFormat`) pickers; times and Hijri date use `.contentTransition(.numericText())`. Relaunch resumes on this page (UI test with launch arguments). |
| **O4.3** | **Theme & appearance** step: appearance (system/light/dark), accent (4 palettes), app icon on iOS (existing `AppIconChoice` + previews). `ThemeRipple`: a circle mask growing from the tap point reveals the new theme over the frame and the screen behind it (Reduce Motion: cross-fade). Icon tile hops onto a small dock. Appearance and accent apply to the onboarding itself immediately (draft theme at the root of the flow). |
| **O4.4** | Strings for both steps via `l10n-porter` (ar + en), VoiceOver labels, Dynamic Type up to AX3 without clipping, unit tests for the draft updates. |

Done when: picking nothing writes nothing (test), each pick lands in its owner's key after Ready (test), the ripple and digit roll look right in ar + en. Stop after O4.4.
