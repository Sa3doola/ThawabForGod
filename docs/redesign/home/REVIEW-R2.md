# Home redesign — round 2 and round 3 review

Reviewed `207cf97` (T5–T6) and `f53d069` (T7–T11) against `PLAN.md` §§3.1–3.8 and the task acceptance criteria. Findings below are limited to observable behavior or a direct mismatch in the shipped path.

## Findings

### 1. High — Recent activity still duplicates Continue reading (T9/T11)

`HomeViewModel.visibleRecentActivities` correctly removes the Quran activity while Continue reading is visible, but `HomeView` still passes `viewModel.recentActivities` to `RecentActivitySection` ([HomeView.swift:217](../../../ThawabForGod/Features/Home/Views/HomeView.swift)). The rendered list therefore never uses the deduplication rule. With a reading position and a Quran activity, Home shows the same place in both the card and a chip at compact, medium and wide widths. The view model tests exercise only the computed property, so they do not catch the missing connection. Pass the visible list and use that same list when deciding whether the section is renderable; otherwise a Quran-only history leaves an empty Recent activity heading after deduplication.

### 2. Medium — After-Isha fallback highlights a past prayer (T6)

When tomorrow's six times cannot be computed but tomorrow's Fajr is available, `stripSchedule` keeps today's schedule ([HomeViewModel.swift:570](../../../ThawabForGod/Features/Home/HomeViewModel.swift)). `stripMarker(for:)` then marks today's Isha as `.current` ([NextPrayerState.swift:129](../../../ThawabForGod/Features/Home/Domain/NextPrayerState.swift)), and the existing test explicitly expects that ([HomeViewModelTests.swift:320](../../../ThawabForGodTests/Home/HomeViewModelTests.swift)). `PLAN.md` §3.8 requires today's fallback strip with **nothing filled**, matching its previous all-dimmed state. At this point Isha has passed and the countdown targets tomorrow's Fajr, so a tinted “current Isha” tile gives the wrong status. Cover this branch with a marker assertion that matches the fallback rule.

### 3. Medium — Loading hero changes height when ready (T11)

`PrayerHeroPlaceholder` uses fixed minimum heights of 288 pt at wide and 360 pt elsewhere ([HomeView.swift:291](../../../ThawabForGod/Features/Home/Views/HomeView.swift)), while `NextPrayerCard` sizes from its actual headline, six tiles and optional night chips ([NextPrayerCard.swift:94](../../../ThawabForGod/Features/Home/Views/Sections/NextPrayerCard.swift)). No shared sizing or measurement ties these heights together. In particular, the placeholder keeps its 360 pt minimum at compact AX sizes, where the ready card changes to a 3×2 strip and stacked night chips; at ordinary wide width the ready split hero can be shorter than its 288 pt placeholder. This violates T11's no-height-change acceptance and moves every section below the hero when local computation finishes. A loading-to-ready layout check at compact, medium, wide and AX5 is needed; give both phases a common sizing rule or reserve the ready layout's height.

## Verification still required by the plan

T13 and T12 remain unchecked. The round 2 and 3 commits include pure layout tests and previews, but no rendered width matrix or UI assertions for RTL placement, VoiceOver traversal at wide width, or preservation of the scroll anchor and countdown during rotation. These are acceptance gates for T13/T12, not additional confirmed bugs from this diff. The review above is source-based; I did not run a simulator or change app code.
