# O7: phase ③ Features, live widgets, Mac floating window

Follow `_common.md`. Plan: §2 "Phase ③ Features", D3, D6, §3.5.

| Task | What |
|---|---|
| **O7.1** | Move the **content** views of the prayer widgets (`NoorWidgets/Views/NextPrayer`, `Countdown`, `HijriDate`, `AllPrayers`) into `Shared/Widgets/UI`, as `QuranAyahOfTheDayContent` already is. The extension keeps its providers and configurations; widget output must look identical (compare with `Screenshots/quran-migration/M8/widgets`). Commit alone. |
| **O7.2** | `Live/LiveLockScreen` (iOS: time, date, Next Prayer + Hijri date + Countdown accessory widgets) and `Live/LiveHomeScreen` (Ayah of the Day, Continue Reading, All Prayers; on Mac a desktop with widgets), fed from the draft: real city, method, digits, theme. Widgets page = Lock Screen, then the camera pulls back to the Home Screen. Mac: no Lock Screen stop. |
| **O7.3** | Feature pages in `OnboardingCatalog+Noor.swift` for iPhone, iPad, Mac: **mushaf** (page → one line → spotlight ayah panel; iPad/Mac spread), **quranSeparated** (translation → tafsir panel), **hadith** (search → result), **calendarMoon** (moon spotlight → month grid), **adhkar** (list → counter). Rects tuned with the focus editor on each device. Copy via `l10n-porter`. Max 3 stops per page, total phase ≤ 45 s if the user only taps Continue. |
| **O7.4** | macOS floating window (from the kit's `OnboardingWindow`, declared in `ThawabForGodApp`): phase ③ moves from the main window into the borderless MacBook window (`.windowStyle(.plain)`, floating level, draggable, centred, restoration disabled); the main window shows `DayRampBackground` + `GirihMotif` placeholder; menu bar extra hidden until onboarding is done. Closing the window early = skip phase ③, not lose phases ①②. |
| **O7.5** | Tests: widget content parity unit tests, catalog per platform, UI test for the Mac window hand-off between phases. |

Done when: reviewed on iPhone SE, iPhone 17 Pro, iPad (both orientations), Mac; tests green. Stop after O7.5.
