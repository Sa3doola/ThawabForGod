# Prayer Times v2: Status

**As of** 2026-12-08, branch `feature/prayer-times-v2` at `ab6c651`, plus T15 uncommitted.
**Sources:** `PLAN.md` §5, every `REVIEW-*.md`, `git log`, and the commits' own diffs.

**Final state:** all 17 tasks are implemented and ticked in PLAN. Every review finding is fixed or closed except one: **REVIEW-C Medium** (the sandboxed Mac has no outgoing-network entitlement, Risk 12). Its commit is titled as the fix but doesn't contain it.

Seven commit messages don't match what the commits contain. The table names the commit that has the work:

- `ed02949` "T6 review fix" also contains all of **T4**.
- `9770ffc` "T4 review fixes" also contains all of **T11**.
- `525f11d` is T7 + T2.
- `1f3c7c3` is T8 + T5.
- `f3818af` "WIP: T10 + T8 review + T8 fixes" is the T10 implementation.
- `9844460` "T9 review fixes" also fixes every REVIEW-T10 finding.
- `ab6c651` "Mac network client entitlement (REVIEW-C)" contains **T14** and `REVIEW-C.md`, but **no entitlement**. `ThawabForGod.entitlements` still has only the app group, and `project.pbxproj` sets no outgoing-connections setting.

`REVIEW-T4.md` and `REVIEW-T8.md` don't record whether each finding was fixed. For those two, the fix column comes from reading the later diffs and tests.

## Tasks

| Task | Owner | Implemented (commit) | Ticked in PLAN | Reviewed (file) | Review findings fixed? (commit or "open: ...") |
|---|---|---|---|---|---|
| T1 Remove tracker | Codex | `48538eb` (fixture), `1595b68` | ☑ | — | Not reviewed |
| T2 Adjustments + recommended | Claude | `525f11d` | ☑ | `REVIEW-wave1.md` (#3, #4) | #3 `a9ba845`. #4 closed by T13 (`5cde3b2`), which deleted the screen it was on |
| T3 Location source | Claude | `972bef4` | ☑ | `REVIEW-wave1.md` (#1, #2) | `a9ba845` (the review file still says "uncommitted") |
| T4 Draft + apply + refresher | Claude | `ed02949` | ☑ | `REVIEW-T4.md` | High and Medium 3 `9770ffc`. Medium 2 (double refresh through `legacySettingsKey`) closed by T13 `5cde3b2`, which removed the key |
| T5 Notifications + BG | Claude | `1f3c7c3` | ☑ | `REVIEW-C.md` | No findings. The on-device BG launch check is still not done (manual list) |
| T6 Month math + `DateRangeText` | Claude | `1595b68` | ☑ | `REVIEW-T6.md` | High `ed02949`. Medium (digits not wired) closed by T12 `0e8592c` |
| T7 Localization keys | Codex | `525f11d` | ☑ | — | Not reviewed |
| T8 Today screen + push nav | Codex | `1f3c7c3` | ☑ | `REVIEW-T8.md` | Mediums and three Lows `f3818af`. The quick-action key Low and the `CLAUDE.md` note are fixed in T15 (uncommitted). Catalog churn needed nothing |
| T9 Home card (R1) | Codex | `312412b` | ☑ | `REVIEW-T9.md` | All (1 Medium, 4 Lows) `9844460`. The `prayerTimesSheetHint` note is fixed in T15 (uncommitted) |
| T10 Prayer Settings sheet | Codex | `f3818af` | ☑ | `REVIEW-T10.md` | All (High, Medium, 4 Lows, Note) `9844460` |
| T11 Location picker + map | Claude | `9770ffc` | ☑ | `REVIEW-C.md` | **Open:** Medium, macOS map tiles and geocoder blocked by the sandbox (no `com.apple.security.network.client`). `ab6c651` is titled as the fix but doesn't contain it |
| T12 Month screen | Codex | `0e8592c` | ☑ | `REVIEW-T12.md` | All (High, Medium, 5 Lows) `dc72b64` |
| T13 Settings tab cleanup | Codex | `5cde3b2` | ☑ | — | Not reviewed |
| T14 UI smoke test | Codex (implemented by Claude) | `ab6c651` | ☑ | — | Not reviewed |
| T15 Docs | Claude | uncommitted | ☑ | — | Not reviewed |
| T16 Offline city dataset | Claude | `596eb4e` | ☑ | — | Not reviewed. The Arabic names still need a native review |
| T17 Place time zone | Claude | `b5e8554` | ☑ | `REVIEW-C.md` | No findings |

`REVIEW.md` reviewed the plan, not a task. All 15 of its items were accepted and folded into the plan (PLAN §7).

## Review findings: final state

| Review | Finding | State |
|---|---|---|
| wave1 #1, #2 (T3) | Manual vs automatic location | Fixed `a9ba845` |
| wave1 #3 (T2) | Recommended default | Fixed `a9ba845` |
| wave1 #4 (T2) | Reset disabled for an explicit recommended choice | Closed: T13 deleted `PrayerCalculationSettingsViewModel` |
| T4 High | Automatic draft previewed the old manual city | Fixed `9770ffc` |
| T4 Medium 2 | One Done could refresh twice (`legacySettingsKey`) | Closed: T13 removed the key, and `PrayerSettingsWiringTests` checks one Done starts one refresh |
| T4 Medium 3 | Apply didn't reload Today | Fixed `9770ffc` |
| T6 High | Edge toggle produced an unloadable month | Fixed `ed02949` |
| T6 Medium | `DateRangeText` ignored the number system | Fixed in T12 `0e8592c` |
| T8 Mediums ×2, Lows ×3 | Today froze; zone untested; caption; deep-link test; previews | Fixed `f3818af` |
| T8 Low | Quick action used `prayerTimesSheetTitle` | Fixed in T15: renamed `todayQuickActionTitle` (uncommitted) |
| T8 Note | `CLAUDE.md` described the week strip and day sheet | Fixed in T15 (uncommitted) |
| T9 Medium, Lows ×4 | Night between midnight and Fajr; Hijri twice; padding; geocode test; fixture default | Fixed `9844460` |
| T9 Note | Card hint used `prayerTimesSheetHint` | Fixed in T15: renamed `todayPrayerTimesHint` (uncommitted) |
| T10 High, Medium, Lows ×4, Note | Restore unreachable; Done waited; location label; preview ×5; deep links; tests; offline "use current" | Fixed `9844460` |
| T12 High, Medium, Lows ×5 | Chevrons in one row; stale month; "—" literal; formatters; colour-only today; reloads; digit test | Fixed `dc72b64` |
| **C Medium (T11)** | **Mac sandbox blocks MapKit and the geocoder** | **Open.** Add Outgoing Connections (Client) in Xcode's Signing & Capabilities for the macOS app. Per `CLAUDE.md`, never by hand |

## Still open outside the reviews

- **Manual checklist** (PLAN §6.2), none done: BG via the debugger's `_simulateLaunchForTaskWithIdentifier` on a device; a notification with the app killed; the widget after Done; the airplane-mode picker; an Arabic + Arabic-Indic pass; the Mac sheet and map (blocked by REVIEW-C).
- **The T16 Arabic city names** have not had a native review.
- **Not reviewed:** T1, T7, T13, T14, T15, T16.
- **Unused keys left behind** by the week strip and the two deleted settings screens. Nothing in source uses their case or raw value: `previousWeekAction`, `nextWeekAction`, `todayAction`, `currentPrayerLabel`, `timeRemainingLabel`, `settingsCalculationSection`, `settingsCalculationFooter`, `settingsCalculationReset`, `settingsCalculationResetConfirm`, `settingsRemindersSection`, `settingsRemindersFooter`, `settingsRemindersDenied`, `settingsRemindersPrayerSection`. T15 renamed keys only and did not delete these.
- **The month's Gregorian/Hijri toggle is usually off screen on iPhone.** It is the list's first row, and the list scrolls to today. Found while writing T14.
- **One UI check is duplicated:** `PrayerMonthChevronTests` (from the T12 fixes) and `PrayerTimesSmokeTests` both test next/previous.
- **Five Quran Mushaf UI failures** from the first status run (`f3818af`, listed in the earlier version of this file) were never checked against `main`. Nothing since has rerun the Quran UI tests.

## Uncommitted changes (T15)

- `CLAUDE.md`: the new flow (Home card → Today push; Today's Calendar and Settings; the draft sheet with Done, Restore and Cancel; the month; the place and its zone; the 7-day window, the window-ending notice and scoped clearing; `PrayerTimesRefresher` and BG refresh). The tracker example, the week strip, the day sheet and the menu bar's "log" row are removed.
- `Shared/Localization/Domain/L10nKey.swift`, `Shared/Resources/Localizable.xcstrings`: `prayerTimesSheetTitle` → `todayQuickActionTitle` (`today_quick_action_title`) and `prayerTimesSheetHint` → `todayPrayerTimesHint` (`today_prayer_times_hint`). The Arabic and English values are unchanged, and the entries were moved to their sorted places.
- `AppQuickAction.swift`, `NextPrayerCard.swift`: use the renamed keys.
- `docs/prayer-times/PLAN.md`: T15 ticked. `docs/prayer-times/STATUS.md`: this file.

## Next tasks

None in the plan. What's left is the REVIEW-C entitlement, the manual checklist, the native Arabic review, and reviews of the unreviewed tasks if wanted.

## Build and test (T15)

Run on the iPhone 18 Pro simulator (iOS 27.0) and macOS, each with its own `-derivedDataPath`.

| Check | Result |
|---|---|
| macOS build | **Pass**, no warnings |
| iOS simulator build | **Pass**, no warnings (the only warning in the log is Xcode's AppIntents metadata note) |
| Unit tests: PrayerTimes, Notifications, Location, DeepLink, Widgets (46 suites, each passed with `-only-testing`) | **Pass**: 362 tests, with `-testLanguage en -testRegion US` |
| `PrayerTimesSmokeTests` (2 UI tests) | **Pass** |

**Without `-testLanguage en`, one test fails:** `PlaceTimeZoneHomeTests.theCaptionNamesTheCity` gets "بتوقيت ⁨Cairo⁩" instead of "Cairo time". On this simulator the app's own preferences hold `AppleLanguages = ["ar-EG", "en-EG"]` (written 02:56 today, by a per-app language switch or a test). `LocalizationManager` resolves strings from `Bundle.main`, which follows that setting, so the test passes `language: .english` and still gets Arabic. That is by design: the language is the system's. T15 didn't cause it. The test depends on the simulator's language, and could pin a bundle, or the suite could set a test language in the scheme. I left the shared simulator's preference alone.
