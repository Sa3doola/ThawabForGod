# Wave 1 review — T2 and T3

Reviewed `525f11d` (T2, bundled with T7) and `972bef4` (T3) against `PLAN.md` and `CLAUDE.md`. This is a commit-diff review; no code was changed.

## Findings

### 1. High — an in-flight GPS result can override a new manual location (T3)

`AppReminderInputs.resolvedCoordinates()` snapshots `prayerPlace` before awaiting `currentCoordinates()` (`ThawabForGod/Core/Notifications/Data/AppReminderInputs.swift:44–63`). If the user selects a manual city while that request is suspended, its live result is returned without checking the current mode. `HomeViewModel.resolveLiveLocation()` has the same ordering (`ThawabForGod/Features/Home/HomeViewModel.swift:284–301`): it checks `.manual` once, then awaits GPS and applies the result. This misses T3's explicit “manual ... GPS never overrides it” criterion. Recheck the current location choice after the await and discard the fix when it is manual; add a transition test that pauses the GPS request, selects a city, then resumes it.

**Fixed** (uncommitted): both re-read the choice after the await. `AppReminderInputs` returns the manual pick over the fix and reads its fallback after the await too. `HomeViewModel.resolveLiveLocation()` calls `adoptManualPick()` before and after and drops the fix. Tests use a `PausedLocationService` (`aCityPickedWhileAFixIsInFlightWins`, `aCityPickedWhileHomesFixIsInFlightWins`); both fail without the fix.

### 2. Medium — Home can show the previous manual city's name with automatic times (T3)

`HomeViewModel.resolvePlaceName()` sets `placeName` for a named manual pick, but never clears it when the choice becomes automatic (`ThawabForGod/Features/Home/HomeViewModel.swift:309–319`). The view model is cached by `AppContainer` (`ThawabForGod/App/AppContainer.swift:798–804`). After switching from manual Cairo to automatic while offline, a later `start()` can update the coordinates while `resolvePlaceName()` returns early on reachability, leaving “Cairo” over the automatic location's times. Clear the old label when the resolved place changes, including when geocoding cannot run, and test manual → automatic while offline.

**Fixed** (uncommitted): `HomeViewModel` records what `placeName` names (`.manual(ManualPlace)` or `.geocoded(Coordinates)`). `resolvePlaceName()` clears a label for any other place *before* the reachability check, and drops a late geocode whose point or choice changed meanwhile. `goingAutomaticOfflineDropsTheManualCitysName` covers manual → automatic offline, with and without a fix; it fails without the fix. Home staying on the manual city's *coordinates* after going automatic with no fix is T4's `reload()`.

### 3. Medium — a non-finite or very large stored adjustment traps on read (T2)

`storedAdjustments` converts a stored `Double` to `Int` before clamping (`Shared/PrayerTimes/Domain/SettingsStore+PrayerTimes.swift:53–60`). `Int(value.rounded())` traps for `NaN`, infinity, or a finite value outside `Int`'s range. The comment explicitly promises a safe clamp for values from a future build, but those values can crash the app, widget, or reminder input path before `PrayerTimeAdjustments` sees them. Validate finiteness and clamp in `Double` space before conversion; test non-finite and oversized stored values.

**Fixed** (uncommitted): `storedAdjustments` skips non-finite values (no correction), clamps to ±30 as a `Double`, then rounds and converts. Tests: `aNonFiniteStoredValueIsNoCorrection` (NaN, ±∞) and `anOversizedStoredValueIsClamped` (±1e300, `Int.max`, −9.3e18). Without the fix the test host traps ("Double value cannot be converted to Int").

### 4. Medium — Reset is hidden for an explicit choice equal to today's recommendation (T2; `CLAUDE.md` preference rule)

`PrayerCalculationSettingsViewModel.hasChoices` now compares the current values with `CalculationConfig.recommended()` (`ThawabForGod/Features/Settings/PrayerCalculationSettingsViewModel.swift:40–45`). A user who explicitly selects the recommended method and Shafi has stored `calculationMethod`/`asrMadhab` keys, yet Reset is disabled. Those keys will still outrank a later region recommendation. `CLAUDE.md` says a stored value is a user choice that must be distinguishable from an unset default. Base Reset availability on whether the relevant keys exist, not only on value equality; test a stored recommended value.

**Not fixed**: skipped by decision. `PrayerCalculationSettingsViewModel` is deleted in T13, and T4's Restore (D1) removes keys rather than comparing values.

## Criteria and scope

- T2's main engine behavior is implemented: five prayer adjustments, ±30 clamping, zero-key removal, region recommendation, and Adhan `adjustments` mapping. The tests cover the 60-second Fajr shift and night-time changes. Finding 3 is a remaining decode bug.
- T3's ordinary manual and automatic paths are implemented for Home, reminders, and widget, with six separate manual keys; writes leave onboarding `latitude`/`longitude` alone. Findings 1–2 are transition cases the tests do not cover.
- `PrayerPlace` carries a zone but consumers still use the device zone by design; applying the place zone is T17, so it is not a T3 finding. The draft/apply conversion of `CalculationSettings` is T4, so its existing immediate-write behavior is not charged to T2.
- No new dependency, forbidden Domain import, project-file edit, or hardcoded user-facing string appears in the T2/T3 diffs. Finding 4 is the `CLAUDE.md` preference-rule violation.
