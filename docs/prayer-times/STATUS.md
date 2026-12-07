# Prayer Times v2: Status

**As of** 2026-12-08, branch `feature/prayer-times-v2` at `f3818af`.
**Sources:** `PLAN.md` §5, every `REVIEW-*.md`, `git log`, and the commits' own diffs.

Four commit messages don't match what the commits contain. The table names the commit that has the work:

- `ed02949` "T6 review fix" also contains all of **T4**.
- `9770ffc` "T4 review fixes" also contains all of **T11**.
- `525f11d` is T7 + T2.
- `1f3c7c3` is T8 + T5.

`REVIEW-T4.md` and `REVIEW-T8.md` don't say whether each finding was fixed. The fix column for those two comes from reading the later diffs and tests.

## Tasks

| Task | Owner | Implemented (commit) | Ticked in PLAN | Reviewed (file) | Review findings fixed? (commit or "open: ...") |
|---|---|---|---|---|---|
| T1 Remove tracker | Codex | `48538eb` (fixture), `1595b68` | ☑ | — | Not reviewed |
| T2 Adjustments + recommended | Claude | `525f11d` | ☑ | `REVIEW-wave1.md` (#3, #4) | #3 `a9ba845`. Open: #4 (Reset hidden for an explicit recommended choice), not fixed by decision because T13 deletes that screen |
| T3 Location source | Claude | `972bef4` | ☑ | `REVIEW-wave1.md` (#1, #2) | `a9ba845` (the review file still says "uncommitted") |
| T4 Draft + apply + refresher | Claude | `ed02949` | ☑ | `REVIEW-T4.md` | High and Medium 3 (Today reload) fixed in `9770ffc`, tests in `PrayerSettingsWiringTests`. Open: Medium 2 (one Done can refresh twice through `legacySettingsKey`), moved to T13 |
| T5 Notifications + BG | Claude | `1f3c7c3` | ☑ | — | Not reviewed. On-device `_simulateLaunchForTaskWithIdentifier` check not done |
| T6 Month math + `DateRangeText` | Claude | `1595b68` | ☑ | `REVIEW-T6.md` | High (edge toggle) fixed in `ed02949`. Open: Medium (`DateRangeText` not wired to the selected number system), moved to T12 |
| T7 Localization keys | Codex | `525f11d` | ☑ | — | Not reviewed |
| T8 Today screen + push nav | Codex | `1f3c7c3` | ☑ | `REVIEW-T8.md` | Both Mediums (Today freezes; place zone untested) and three Lows (caption rule, deep-link assertion, previews) fixed in `f3818af`. Open: Low `prayerTimesSheetTitle` quick-action key and the `CLAUDE.md` note, both moved to T15. Low catalog churn is already committed; there is nothing left to fix |
| T9 Home card (R1) | Codex | — | ☐ | — | — |
| T10 Prayer Settings sheet | Codex | `f3818af` (commit titled "WIP") | ☑ | — | Not reviewed. Its PLAN note says "focused tests", not the full suite |
| T11 Location picker + map | Claude | `9770ffc` | ☑ | — | Not reviewed. Risk 12 open (sandboxed Mac has no outgoing-connections entitlement) |
| T12 Month screen | Codex | — | ☐ | — | — |
| T13 Settings tab cleanup | Codex | — | ☐ | — | — |
| T14 UI smoke test | Codex | — | ☐ | — | — |
| T15 Docs | Claude | — | ☐ | — | — |
| T16 Offline city dataset | Claude | `596eb4e` | ☑ | — | Not reviewed (wave 1 covered T2 and T3 only). Arabic names not yet checked by a native reviewer |
| T17 Place time zone | Claude | `b5e8554` | ☑ | — | Not reviewed |

`REVIEW.md` reviewed the plan, not a task. All 15 of its items were accepted and folded into the plan (PLAN §7).

## Open review findings

1. **REVIEW-T4 Medium 2**: Done can run the refresher twice, once from `ApplyPrayerSettingsUseCase` and once from `RootView`'s `legacySettingsKey` `onChange` (still at `RootView.swift:69`). Moved to **T13**.
2. **REVIEW-T6 Medium**: `DateRangeText` takes a formatting closure. Nothing connects it to the selected `NumberSystem`. Moved to **T12**.
3. **REVIEW-T8 Low**: the quick action still uses `.prayerTimesSheetTitle` (`AppQuickAction.swift:74`), named after the deleted sheet. Moved to **T15**.
4. **REVIEW-T8 Note**: `CLAUDE.md` still describes the week strip (line 53) and the `.prayerTimes` deep link as opening "the day sheet" (line 121). Moved to **T15**.
5. **REVIEW-wave1 #4**: Reset is disabled for an explicit choice equal to the recommendation. Not fixed by decision; it goes away when T13 deletes `PrayerCalculationSettingsViewModel`.

Other open items outside the reviews:

- Risk 12: Mac map tiles and the geocoder need `com.apple.security.network.client`.
- The T5 on-device BG launch check has not been done.
- The T16 Arabic city names have not had a native review.
- T1, T5, T7, T10, T11, T16 and T17 have no review file.

## Uncommitted changes

None. `git status` was clean at `f3818af`, and there are no stashes. This file is the only new change. The branch has no upstream.

## Next tasks (all dependencies done)

- **T9** Home card: needs T2, T3, T7, T8, T17, all done.
- **T12** Month screen: needs T6, T7, T8, T10, all done. It must also close REVIEW-T6 Medium.
- **T13** Settings tab cleanup: needs T10, done. It must also close REVIEW-T4 Medium 2.

This counts T10 as done because PLAN ticks it, even though its commit is titled WIP. Still blocked: **T14** (needs T12) and **T15** (needs everything).

Waves ④ and ⑤ share files. T12 must come after T10, which it now does. T9 and T12 don't overlap. T13 and T12 both edit `AppContainer`, but only their own factory functions.

## Build and test

Run at `f3818af` on the iPhone 18 Pro simulator (iOS 27.0), with its own `-derivedDataPath`. No other `xcodebuild` was running.

| Check | Result |
|---|---|
| iOS simulator build | **Pass**, no warnings |
| macOS build | **Pass**, no warnings |
| Unit tests (`-skip-testing:ThawabForGodUITests`) | **Pass**: 1,495 tests in 175 suites |
| UI tests | **Skipped** at the owner's request |

The UI run was stopped partway: 38 of 105 tests had run. 33 passed and 5 failed:

- `QuranLaunchTests.testLaunchOpensMushafPage`
- `QuranImmersiveTests.testLaunchOptionStartsImmersive`
- `QuranImmersiveTests.testTapsNeverTurnAndFooterTogglesChrome`
- `QuranLibraryTests.testFullBuildShowsFourTabsAndThePageGrid`
- `OnboardingScreenshotTests.testMushaf`

All five are Quran Mushaf-page flows. This branch changes no Quran code, but it does change `RootView` and `AppSectionView`. Whether these failures predate the branch has not been checked.
