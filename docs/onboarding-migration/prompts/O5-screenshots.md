# O5: screenshot pipeline

Follow `_common.md`. Plan: §1 D9, §4.

| Task | What |
|---|---|
| **O5.1** | Extend `OnboardingLaunchOptions` (DEBUG only) with `-screenshotMode`: fixed `ClockService` at **Friday 2026-03-06** (check the app's Hijri engine shows about 17 Ramadan 1447 and adjust ±1 day if not; report the result), coordinates Makkah, seeded in-memory SwiftData (2 bookmarks, a reading position on page 50, recent activity, prayer tracker with 3 prayers done), reminders all on, onboarding skipped, `-appearance light|dark` forcing `ThemeManager` without persisting. |
| **O5.2** | `ThawabForGodUITests/Onboarding/OnboardingScreenshotTests.swift`: captures **home, prayerTimes, remindersSettings, mushaf, quranSeparated (with tafsir panel open), hadith, calendarMoon, adhkar**, and on Mac also **menuBar**, via existing `noor://` deep links or navigation. Writes `<device>/<lang>/<appearance>/<name>.png` when `TEST_RUNNER_ONBOARDING_SCREENSHOT_DIR` is set (same pattern as `QuranScreenshotTests`). Waits for content, never sleeps blindly. |
| **O5.3** | `Tools/OnboardingShots/run.sh`: for iPhone 17 Pro, iPad Pro 13-inch (M5) and macOS × `-AppleLanguages (ar)` / `(en)` (+ matching `-AppleLocale`) × light/dark: boots the simulator, `xcrun simctl status_bar … override --time 9:41 --batteryState charged --batteryLevel 100`, `simctl ui … appearance`, runs only `OnboardingScreenshotTests`. Raw output to `Screenshots/onboarding/raw/` (git-ignored). |
| **O5.4** | `Tools/OnboardingShots/import_assets.py`: resizes (phone 50%, pad 40%, mac 50%) with `sips`, encodes JPEG q≈0.8, writes one imageset per name under `Resources/Assets.xcassets/Onboarding/` with **localization (ar, en) × luminosity (any, dark) × idiom (iphone, ipad, mac)** variants in `Contents.json`. Prints a size report per idiom and **exits non-zero above 8 MB** for any one idiom. Remove the O1 preview mock images once real ones exist. |
| **O5.5** | README in `Tools/OnboardingShots/` with the exact commands and how to re-run one device/language. |

You can't run the simulators headless here reliably: build the test target (`build-for-testing`, iOS + macOS) and stop. **Saad runs `run.sh` and `import_assets.py` himself**, then starts O6. Stop after O5.5.
