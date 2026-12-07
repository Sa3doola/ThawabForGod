# T4 review — draft, apply, and refresher

Reviewed commit `ed02949` (`T6 review fix`) after locating T4's files with `git log --oneline` and inspecting them with `git show ed02949`. The commit bundles T4 with a T6 fix; findings below concern only the T4 diff. No code was changed.

## Findings

### High — switching a draft from manual to automatic previews the old manual city

`AppContainer.makePrayerSettingsViewModel()` says its preview uses the draft's place, but its `.automatic` branch reads `store.prayerPlace?.coordinates` (`ThawabForGod/App/AppContainer.swift`, lines 759–765). While the stored location is manual, `prayerPlace` resolves to that manual point. Open settings with Cairo saved, select Automatic without pressing Done, and `previewSchedule` still computes Cairo's times rather than the automatic location's `bestKnownCoordinates`. This misses §3.2's draft-only preview behavior. It also means the preview cannot return `nil` for an automatic location with no known coordinates, because the branch falls back to Makkah. The T4 tests cover draft writes but never exercise `previewSchedule` across a manual → automatic edit or with no automatic position.

### Medium — Apply can refresh reminders and widgets twice

`ApplyPrayerSettingsUseCase.propagate()` reloads the calculation and reminder mirrors and then calls the refresher (`ApplyPrayerSettingsUseCase.swift`, lines 57–64). Those mirror updates also change `RootView.legacySettingsKey`, whose `.onChange` starts another `refresher.refresh()` (`RootView.swift`, lines 69–80). For a Done that changes a method, adjustment, or reminder, the second request may overlap and coalesce, or arrive after the first run and execute sequentially. The production path therefore does not guarantee the T4 acceptance criterion that Apply performs steps 1→6 **once**. The order test uses an isolated `ApplyPrayerSettingsUseCase` harness; it does not mount `RootView`, so it cannot catch this duplicate trigger. The comment calls this temporary until T13, but it remains a T4 acceptance gap while both routes are active.

### Medium — step 3 does not reload the Today screen

PLAN §3.3 names Home, Today, and the menu bar in the synchronous screen-reload step. `AppContainer.reloadPrayerScreens()` (`AppContainer.swift`, lines 770–777) reloads Home and the macOS menu bar only. T4 was committed before the Today ViewModel was introduced, but the T4 acceptance criterion was ticked without a corresponding Today reload hook or test. A later settings apply while Today remains visible can leave its times from the previous calculation until the screen appears again. The T4 integration test's step-3 spy checks mirror values only, not the named screens.

## Criteria checked

The diff-save repository writes only changed fields; Restore removes the D1 key set while preserving onboarding and last-known coordinates; Dismiss drops the draft without writing. The refresher serializes overlapping requests in the focused test, and widget reload follows the reminder refresh. The widget timeline test reads the same store after Done and Restore. No T4 Domain file imports SwiftUI/UIKit, and the new ViewModel uses `@Observable`. The gaps above are in the production preview and wiring that the focused harness does not cover.
