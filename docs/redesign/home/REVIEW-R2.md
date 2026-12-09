# Home redesign — round 2 and round 3 review

Reviewed `207cf97` (T5–T6) and `f53d069` (T7–T11) against `PLAN.md` §§3.1–3.8 and the task acceptance criteria. Findings below are limited to observable behavior or a direct mismatch in the shipped path.

## Findings

### 1. High — Recent activity still duplicates Continue reading (T9/T11)

`HomeViewModel.visibleRecentActivities` correctly removes the Quran activity while Continue reading is visible, but `HomeView` still passes `viewModel.recentActivities` to `RecentActivitySection` ([HomeView.swift:217](../../../ThawabForGod/Features/Home/Views/HomeView.swift)). The rendered list therefore never uses the deduplication rule. With a reading position and a Quran activity, Home shows the same place in both the card and a chip at compact, medium and wide widths. The view model tests exercise only the computed property, so they do not catch the missing connection. Pass the visible list and use that same list when deciding whether the section is renderable; otherwise a Quran-only history leaves an empty Recent activity heading after deduplication.

**Fixed.** `HomeView` now passes `viewModel.visibleRecentActivities` to `RecentActivitySection`, and the decision about which sections to draw moved from the view into `HomeViewModel.renderableSections`. That rule judges Recent activity on the same visible list, so a Quran-only history beside the Continue reading card draws no section. Unit tests in `HomeViewModelTests`: `recentActivityIsRenderedFromTheVisibleList`, `aQuranOnlyHistoryBesideTheCardDrawsNoRecentActivity`, and `aQuranOnlyHistoryWithTheCardHiddenDrawsRecentActivity` (the chip is the only way back when the card is hidden). The view-to-view-model connection is asserted end to end by the UI test `HomeLayoutTests.testRecentActivityLeavesOutTheQuranBesideContinueReading`: in screenshot mode the section holds the Adhkar chip and no Quran chip.

That fix exposed a race in the DEBUG screenshot seed. Home reads recent activity once, and a read that caught only the Quran's record now correctly drew no section, which made the Home UI tests flaky. `OnboardingScreenshotMode.seed` now records the Adhkar activity before the Quran's, after the reading position as before. `HomeUITest.launch` waits for Recent activity before a test starts.

### 2. Medium — After-Isha fallback highlights a past prayer (T6)

When tomorrow's six times cannot be computed but tomorrow's Fajr is available, `stripSchedule` keeps today's schedule ([HomeViewModel.swift:570](../../../ThawabForGod/Features/Home/HomeViewModel.swift)). `stripMarker(for:)` then marks today's Isha as `.current` ([NextPrayerState.swift:129](../../../ThawabForGod/Features/Home/Domain/NextPrayerState.swift)), and the existing test explicitly expects that ([HomeViewModelTests.swift:320](../../../ThawabForGodTests/Home/HomeViewModelTests.swift)). `PLAN.md` §3.8 requires today's fallback strip with **nothing filled**, matching its previous all-dimmed state. At this point Isha has passed and the countdown targets tomorrow's Fajr, so a tinted “current Isha” tile gives the wrong status. Cover this branch with a marker assertion that matches the fallback rule.

**Fixed.** `NextPrayerState.stripMarker(for:)` returns `.passed` for all six markers when the countdown is for tomorrow but the strip has fallen back to today's six. Nothing is filled or tinted, which is §3.8's fallback and the strip's old after-Isha look. The doc comment says why. `HomeViewModelTests.afterIshaWithTomorrowIncompleteTheStripKeepsTodaysSix` now asserts `.passed` for every prayer, replacing the old `.current` Isha expectation.

### 3. Medium — Loading hero changes height when ready (T11)

`PrayerHeroPlaceholder` uses fixed minimum heights of 288 pt at wide and 360 pt elsewhere ([HomeView.swift:291](../../../ThawabForGod/Features/Home/Views/HomeView.swift)), while `NextPrayerCard` sizes from its actual headline, six tiles and optional night chips ([NextPrayerCard.swift:94](../../../ThawabForGod/Features/Home/Views/Sections/NextPrayerCard.swift)). No shared sizing or measurement ties these heights together. In particular, the placeholder keeps its 360 pt minimum at compact AX sizes, where the ready card changes to a 3×2 strip and stacked night chips; at ordinary wide width the ready split hero can be shorter than its 288 pt placeholder. This violates T11's no-height-change acceptance and moves every section below the hero when local computation finishes. A loading-to-ready layout check at compact, medium, wide and AX5 is needed; give both phases a common sizing rule or reserve the ready layout's height.

**Fixed.** Both phases now share one sizing rule. `PrayerHeroPlaceholder` (in `NextPrayerCard.swift`) is the hero itself, drawn in placeholder mode from `NextPrayerState.placeholder`, a day with six times, a night and a prayer still to come. Its night stands in for the one the view model has not computed yet. The old stack of bars on 288 and 360 pt minimums is deleted. Measuring this turned up three more sources of height change, each fixed:

- **`.redacted` changes layout.** Redacted text ignores the strip's line limit and scale factor, so the same day redacted measured 6 pt short at compact and 28 pt out at AX5. The placeholder lays out the real arrangement hidden, to size the card, and draws the redacted copy over it, clipped.
- **The ready hero itself changed height as the prayers passed.** The eyebrow's symbol is the upcoming prayer's, and the symbols differ in height, so the hero grew or shrank by up to 4 pt at compact and 6 pt at AX5 when the next prayer changed. The symbol now sits in a box the caption's size (`@ScaledMetric`). At AX sizes the strip also moved by 2 pt, because the next tile's semibold labels shrink further. Each strip line (`DayMarkerLine`) now reserves the height of an unshrunk line.
- **The "Cairo time" caption arrived with the schedule.** For a place on another clock, the loading meta row was therefore a line shorter. `HomeViewModel` now resolves it at init, as it does the Hijri date.

`PrayerHeroPlaceholderTests` measures the loading and ready heroes in a hosting controller at compact (390), medium (700), wide (1100), AX5 at 390 and AX5 at 1100, and requires them equal to half a point. It also requires the ready hero to be one height whichever prayer is next (compact, wide, AX5). Both previews are added: "Loading" and "Loading · wide".

The placeholder cannot reserve two things before the day is computed. A day with no computable night (polar) has a ready card one chip row shorter. After Isha, the eyebrow's "tomorrow" can wrap at the largest sizes. Both cases are rare and cost a few points, not a different card.

## Verification still required by the plan

T13 and T12 remain unchecked. The round 2 and 3 commits include pure layout tests and previews, but no rendered width matrix or UI assertions for RTL placement, VoiceOver traversal at wide width, or preservation of the scroll anchor and countdown during rotation. These are acceptance gates for T13/T12, not additional confirmed bugs from this diff. The review above is source-based; I did not run a simulator or change app code.
