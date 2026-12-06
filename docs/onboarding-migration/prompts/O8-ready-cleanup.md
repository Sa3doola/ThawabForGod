# O8: Ready, hand-off, replay, cleanup

Follow `_common.md`. Plan: §2 "Ready", D8, §6, O8.

| Task | What |
|---|---|
| **O8.1** | **Ready** page: summary rows (language, digits, theme, city, reminders on/off, login item on Mac), each *Edit* → `coordinator.jump(to:)` with the camera flying back, then returning to Ready. *Start* runs `CompleteOnboardingUseCase`. |
| **O8.2** | **Hand-off**: the device frame scales to fill the screen and dissolves into `MainInterfaceView` (matched geometry or a scale + cross-fade; no flash of the old screen), success haptic on iOS. Mac: the floating window shrinks toward the main window and closes. Reduce Motion: plain cross-fade. |
| **O8.3** | Settings → About: **Replay welcome tour** (full run, writes nothing unless touched again). **What's New**: bumping `OnboardingVersion.current` shows only `.features` pages with a newer `since`, then Ready-less hand-off. |
| **O8.4** | UI tests (`ui-test-writer`): skip-all → Home; full run; Arabic run (pager and swipe direction); Reduce Motion; language step → relaunch → resume; What's New path; Mac window hand-off. |
| **O8.5** | Cleanup: delete the old `OnboardingContainerView`, `OnboardingScaffold`, old step views and `OnboardingStep` if unused; remove `SettingsKey.onboardingCompleted` only after the migration reads it once (keep the read, drop writes). Update `CLAUDE.md` (an Onboarding section: phases, catalog file, focus editor, screenshot pipeline, keys), `ARCHITECTURE.md`, `README.md`. Save flow recordings/screenshots to `Screenshots/onboarding/flow/`. |

Run the full unit + UI suites on iOS and macOS. Done when: everything green, `rules-checker` clean, ready to merge. Stop after O8.5 with a merge checklist.
