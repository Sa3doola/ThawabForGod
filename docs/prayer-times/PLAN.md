# Prayer Times v2: Plan

**Status: FINAL** (review resolved, see §7)
**Branch:** `feature/prayer-times-v2`, cut from `onboarding-migration` @ `665eb24`
**Reads with:** `CLAUDE.md`, `docs/prayer-times/REQUIREMENTS.md`, `docs/prayer-times/REVIEW.md`

> Paths below are as they are **on this branch**. `stash@{0}` (onboarding-migration WIP) moves
> `Shared/PrayerTimes/Domain/*` into `Entities/`, `Interface/`, `UseCase/`. See Risk 1.

---

## 1. Current state

### 1.1 Prayer engine and domain (`Shared/PrayerTimes`)

| File | What it does today | Change |
|---|---|---|
| `Data/PrayerTimeEngine.swift` | Only Adhan importer. Builds `PrayerSchedule`, **already uses `Adhan.SunnahTimes`** for `NightTimes`. Maps method + madhab. Civil day from a calendar fixed at init (`.autoupdatingCurrent`). | Map `PrayerTimeAdjustments` → `parameters.adjustments` (user adjustments, **not** `methodAdjustments`). Take the civil day in the **place's** time zone (T17). |
| `Domain/CalculationConfig.swift` | `method` + `madhab`; `.default` = MWL/Shafi. | Add `adjustments: PrayerTimeAdjustments` (default `.zero`). Add `static func recommended(for region:)`. |
| `Domain/PrayerCalculationMethod+Region.swift` | Region → recommended method (used by onboarding). | Reused by `CalculationConfig.recommended`. |
| `Domain/SettingsStore+PrayerTimes.swift` | `storedCalculationConfig`, `storedCoordinates`, `lastKnownCoordinates`, `bestKnownCoordinates` (lastKnown ?? stored). | Decode adjustments independently. Add `prayerPlace` (manual keys win, §3.2). |
| `Domain/NightTimes.swift`, `PrayerSchedule.swift` | `schedule.night` = middle of night + last third; `nil` when uncomputable. | None. |
| `Domain/GetPrayerScheduleUseCase.swift` | Schedule, upcoming (rolls to tomorrow's Fajr), previous. | Place-aware signature (T17). |
| `UI/CalculationSettings.swift` | `@Observable` owner of `CalculationConfig`. Writes keys immediately. `reset()` clears keys. | Becomes an in-memory mirror updated only by the apply pipeline. |

### 1.2 Home, Today sheet, navigation

| File | What it does today | Change |
|---|---|---|
| `Features/Home/Views/Sections/NextPrayerCard.swift` | Next prayer, countdown, rail, `DayPrayerStrip`. Tap opens the **sheet**. Place name is **commented out**. No Hijri date or night times. | R1 content (T9). Tap pushes `.todayPrayerTimes` (T8). |
| `Features/Home/HomeViewModel.swift` | Phase, countdown, `placeName`, `hijriDate`, live GPS override, **tracker** state. | Drop tracker (T1). Use `PrayerPlace` (T3/T17). Expose `night`. Add `reload()`. |
| `Features/Home/HomeCoordinator.swift` | `Destination` enum + `isShowingPrayerTimes` sheet flag. | Remove the flag. Add `.todayPrayerTimes` (T8), `.prayerMonth` (T12), `isShowingPrayerSettings` (T10). |
| `Features/Home/Views/HomeCoordinatorView.swift` | Hosts the stack. Presents `PrayerTimesSheet`. | T8 push Today. T10 settings sheet. T12 month destination. |
| `Features/Home/Views/HomeView.swift` | `showPrayerTimes` + `isShowingPrayerTimes` binding. Renders `.prayerTracker`. | Remove both. |
| `Features/Home/PrayerTimesSheetViewModel.swift` | Selected day, week strip, standing dots, reminder bells, **tracker**. | → `TodayPrayerTimesViewModel` (today only). Week strip dropped (D7). |
| `Features/MenuBar/PrayerTimesSheet.swift` | The day sheet (misfiled under MenuBar). `TrackerHeader`, completion circles. | → `Features/PrayerTimes/Views/TodayPrayerTimesView.swift`, pushed. |
| `App/AppContainer+DeepLink.swift` | `.prayerTimes` → pop to root + present the sheet. | → pop to root + push `.todayPrayerTimes`. |
| `App/AppSectionView.swift` | Passes `prayerTimesSheetViewModel()` into Home. | Pass the new VMs instead. |

### 1.3 Settings screens (today: immediate-write)

| File | Today | Change |
|---|---|---|
| `Features/Settings/PrayerCalculationSettingsViewModel.swift` + `Views/Screens/PrayerCalculationSettingsView.swift` | Method + madhab, writes on change. | **Delete** (T13). |
| `Features/Settings/RemindersSettingsViewModel.swift` + `Views/Screens/RemindersSettingsView.swift` | 5 toggles, writes on change. | **Delete** (T13). |
| `Features/Settings/Domain/SettingsRoute.swift` | `.prayerCalculation`, `.reminders`. | One `.prayerTimes` row that presents the same sheet (D4). |
| `Core/Notifications/UI/ReminderPreferences.swift` | `@Observable` enabled set. Writes immediately. Unset = **on**. | Mirror only, updated by apply. |

### 1.4 Location

| File | Today | Change |
|---|---|---|
| `Core/Location/Domain/LocationService.swift` | Authorization + one-shot fix. | Re-read authorization on `scenePhase == .active` and expose it observably (T11). |
| `Core/Location/Data/CoreLocationService.swift` | Only CoreLocation importer. Records `lastKnown*` on every fix. | None. |
| `Core/Location/Data/CoreLocationPlaceNameResolver.swift` | `CLGeocoder` reverse geocode (name only). | Also return `placemark.timeZone` for map picks (T11/T17). |
| `Features/Onboarding/Domain/OfflineCity.swift` | **5 cities** (enum), coordinates + `L10nKey`. No time zone. | Replaced by a bundled dataset (T16) under `Core/Location`. Onboarding reads the same list. |
| *(none)* | **No MapKit anywhere.** | Map picker (`Map` + `MapReader`, iOS 17 / macOS 14+). |

### 1.5 Notifications and background

| File | Today | Change |
|---|---|---|
| `Core/Notifications/Domain/PrayerReminderPlanner.swift` | `windowDays = 10`, obligatory + enabled, sorted, clamped to 64. | `windowDays = 7`. Add the "window ending" notice (§3.4). |
| `Core/Notifications/Data/UserNotificationService.swift` | Serialized refresh. **Clears with `removeAllPendingRequests()`** (every app notification). | Clear only identifiers with the `prayer-reminder.` prefix plus the notice id, using `pendingRequestIdentifiers()` (already on the client). |
| `Core/Notifications/Data/NotificationCenterClient.swift` | Has `pendingRequestIdentifiers()`, `removeAllPendingRequests()`. | Add `removePendingRequests(withIdentifiers:)`. |
| `Core/Notifications/Data/AppReminderInputs.swift` | Live GPS if authorized, else `bestKnownCoordinates`. | Use `PrayerPlace`. Manual mode never asks GPS. |
| `Core/Notifications/Data/BackgroundRefreshScheduler.swift` | `BGAppRefreshTask` `com.Sa3dola.ThawabForGod.refreshReminders`, earliest +24 h, rebooks first. Reminders only. | Runs `PrayerTimesRefresher.refresh(.background)`. |
| `App/QuickActions/AppSceneDelegate.swift` | Registers the BG handler in `didFinishLaunching`. | None. |
| `ThawabForGod/Info.plist` (+ `GENERATE_INFOPLIST_FILE = YES`) | Permitted identifier ✅ (source + build setting). **`UIBackgroundModes` absent** ❌. | Add `UIBackgroundModes = [fetch]` to the source plist. A test asserts it in the **built** plist. |
| `App/RootView.swift` | `.task(id: reminderKey)` (config + prayers) **and** foreground → `refillReminders()`. | Both call the refresher. The key becomes `language` only. |

### 1.6 Widgets and App Group

| File | Today | Change |
|---|---|---|
| `Shared/Settings/Data/SharedDefaults.swift` + the app's `UserDefaultsSettingsStore` | The whole settings store is the App Group suite. | None. Every new `SettingsKey` is widget-visible. |
| `Shared/Widgets/Domain/NextPrayerTimeline.swift` (via `NextPrayerProvider`) | `bestKnownCoordinates` + `storedCalculationConfig ?? .default`. Device time zone. | `prayerPlace` (coordinates + time zone) + `storedCalculationConfig ?? .recommended`. |
| `Core/Widgets/Data/WidgetCenterRefresher.swift` | `reloadAllTimelines()`. | Called by the refresher after the reminder refresh completes. |
| `Features/MenuBar/MenuBarPanelViewModel.swift` | Reuses `NextPrayerTimeline`. **Tracker logging row.** | Drop tracker. Rebuild on apply. |

### 1.7 Hijri calendar

| File | Today | Change |
|---|---|---|
| `Shared/Calendar/Data/HijriDateService.swift` | Date → `HijriDate`, Umm al-Qura + `hijriDayOffset`, device time zone. | Place time zone for labels (T17). |
| `Shared/Calendar/Data/HijriCalendarService.swift` | `monthGrid(for: HijriMonthKey)`, offset-aware, years 1318…1500. | Source of Hijri month days (T6). |
| `Shared/Calendar/Domain/MonthGrid.swift` | `MonthGrid`, `HijriMonthKey` (has `next` / `previous`). | None. |
| `Features/Calendar/Domain/GregorianMonthSpan.swift` | Formats **month names** ("Jul – Aug 2026"), not day ranges. | Not reused for the header. New `DateRangeText` (T6). |

---

## 2. Answers to the open questions (REQUIREMENTS §2)

| Question | Answer |
|---|---|
| Midnight / last third via `SunnahTimes`? | **Already there.** `PrayerTimeEngine` returns `PrayerSchedule.night`; `nil` when the next day is uncomputable. R1/R2 only render it. |
| Adjustments via `PrayerAdjustments`? | **Not present.** Domain `PrayerTimeAdjustments`: the **5 obligatory prayers only**, whole minutes, clamped ±30. Mapped to `CalculationParameters.adjustments`. Five `SettingsKey`s (`adjustFajr`…`adjustIsha`); a key is **removed** at 0. Night times follow adjusted Maghrib and Fajr. |
| Does the widget read a shared App Group store? | **Yes.** The settings store is the App Group suite. **Gaps:** manual location is overridden by the GPS cache, and the widget assumes the device time zone. Fixed by T3 + T17. |
| Is `BGTaskScheduler` set up? | **Partly.** Identifier, handler and booking ✅. **`UIBackgroundModes: fetch` missing** ❌, so the task never runs. Fixed in T5. macOS has no BGTaskScheduler: refill on launch, foreground and apply. |
| Weekly refresh with a 7-day window? | Daily `earliestBeginDate` (+24 h). Each run re-plans 7 days. **Platform limit:** iOS may never run it (BAR off, Low Power, force-quit), so continuity is *not* guaranteed without an app open. The fallback is §3.4's window-ending notice. |

### Decisions

| # | Decision | Why |
|---|---|---|
| D1 | **Restore** removes every prayer-settings key: method, madhab, 5 adjustments, 5 reminders, `locationMode`, and all `manual*` location keys. Result: automatic location, region-recommended method, Shafi, zero adjustments, all reminders on. Onboarding's `latitude`/`longitude` are **not** prayer settings (they are the first-run answer and the no-GPS fallback), so they survive. A manual pick never writes them (§3.2), so Restore cannot resurrect a manual city. | Project rule: never store defaults. Manual keys are separate, so "reset" is exact. |
| D2 | BG earliest +24 h. Window 7 days. Plus a window-ending notice. | REVIEW H3. |
| D3 | Unset calculation = `CalculationConfig.recommended(for: Locale.current.region)` everywhere. | Restore equals a fresh install's suggestion without writing it. |
| D4 | The Prayer Settings sheet is the only editor. The Settings tab row presents it. | One editing model. |
| D5 | Offline cities become a bundled JSON dataset with time zones (T16). | 5 cities is not a fallback. |
| D6 | **A place carries its time zone.** Automatic = device zone. Manual = the city's or the placemark's zone (device zone if unknown). Civil day, Hijri label, displayed times and month rows use the place zone. A "City time" caption appears when it differs from the device zone. Reminders fire at the absolute instant. | REVIEW H2: device-zone maths shows the wrong day and clock for a distant city. |
| D7 | Today drops the week strip. Other days live in R4. | R2 says "today". |
| D8 | Sunrise is **not** adjustable. ±30 min clamp. | R3 says per *prayer*. ±30 covers mosque *ihtiyāṭ* offsets (typically ±1–10) with headroom, and keeps adjacent times ordered (the shortest Maghrib→Isha gap in the supported methods is well over 60 min outside polar days). |

---

## 3. Target design

### 3.1 Layers

| Layer | New / changed types | Location |
|---|---|---|
| **Domain** | `PrayerTimeAdjustments` (5 × `Int`, `.zero`, clamp ±30) | `Shared/PrayerTimes/Domain/` |
| | `CalculationConfig.adjustments`, `.recommended(for:)` | same |
| | `PrayerLocation` = `.automatic` \| `.manual(ManualPlace)`; `ManualPlace { coordinates, name, cityID?, timeZoneID? }` | same |
| | `PrayerPlace { coordinates, timeZone, name? }`: the *resolved* place every consumer uses | same |
| | `PrayerSettings { location, calculation, reminders }`, `Equatable` | same |
| | `PrayerSettingsRepositoring` (`load`, `save(_:from:)` writes changed keys only, `reset`) | same |
| | `PrayerMonth`, `PrayerMonthDay`, `PrayerMonthKind`, `GetPrayerMonthUseCase`, `DateRangeText` | `Shared/PrayerTimes/Domain/` |
| | `OfflineCity` (struct from the dataset: `id, nameEN, nameAR, country, lat, lon, timeZoneID`), `OfflineCityRepositoring` | `Core/Location/Domain/` |
| **Data** | `SettingsStorePrayerSettingsRepository`. New keys (all in `Shared/Settings/Domain/SettingsStore.swift`): `adjust*` ×5, `locationMode`, `manualLatitude`, `manualLongitude`, `manualName`, `manualCityID`, `manualTimeZone` | `Shared/PrayerTimes/Data/` |
| | `SettingsStore.prayerPlace`: manual → manual keys + zone. Automatic → `lastKnown ?? stored`, device zone. | `Shared/PrayerTimes/Domain/SettingsStore+PrayerTimes.swift` |
| | `BundledOfflineCityRepository` over `Resources/Cities/offline-cities.json` | `Core/Location/Data/` |
| **App** | `PrayerTimesRefresher` (`@MainActor`, serialized, §3.3) | `ThawabForGod/App/` |
| **Features** | `Features/PrayerTimes/`: `TodayPrayerTimes*`, `PrayerSettingsViewModel` + `PrayerSettingsSheet`, `LocationPickerViewModel` + `MapLocationPicker` + `OfflineCityList`, `PrayerMonth*`, `ApplyPrayerSettingsUseCase` | |

### 3.2 PrayerSettings: draft → Done / Restore / Dismiss

```
open        ─► original = repo.load(); draft = original
edit        ─► mutate draft only (preview row = today's times from draft)
Done        ─► draft == original ? dismiss : apply(draft) ─► dismiss
Restore     ─► confirm ─► repo.reset(); apply(repo.load()) ─► dismiss
Dismiss/swipe ─► drop draft
foreground  ─► re-read location auth, notification auth, reachability; revalidate draft
```

| Item | Rule |
|---|---|
| Not drafted | Permission requests and "Open Settings" act immediately (system state). |
| Notifications row | `authorized` → 5 toggles. `notDetermined` → "Allow". `denied` → "Open Settings" (`UIApplication.openNotificationSettingsURLString`; Mac: the Notifications pane URL). |
| Location row | Status (enabled / disabled) always. `authorized && online` → "Use current location" + "Pick on map". Otherwise → `OfflineCityList`. |
| Manual pick | Writes `draft.location = .manual(...)` with the zone: the dataset's zone, or `placemark.timeZone` for a map pick. Never touches `latitude`/`longitude`. |
| **Resume revalidation** (REVIEW M8) | Re-read on `scenePhase == .active` and on reachability change. A `.manual` draft stays valid (needs no permission). An `.automatic` draft under newly-`denied` auth stays automatic (falls back to last known) and shows a warning row. Picker options swap live with the draft kept. If notification auth is lost, reminder toggles hide but their draft values are kept. |

### 3.3 What "apply" triggers: `PrayerTimesRefresher`

Triggers: **apply**, **launch**, **foreground**, **language change**, **BG task**. It replaces `RootView.refillReminders()`.

| Step | Apply | Launch / fg / lang | BG |
|---|:-:|:-:|:-:|
| 1. `repo.save(draft, from: original)` (sync, App Group) | ✅ | – | – |
| 2. Update mirrors (`CalculationSettings`, `ReminderPreferences`, location) | ✅ | – | – |
| 3. Reload `HomeViewModel`, Today VM, `MenuBarPanelViewModel` | ✅ | – | – |
| 4. `notificationService.refreshSchedule()` | ✅ | ✅ | ✅ |
| 5. `widgets.reloadAll()`, **after** 4 completes | ✅ | ✅ | ✅ |
| 6. `scheduleNextRefresh()` (iOS) | ✅ | ✅ | ✅ (also first) |

**Concurrency** (REVIEW M9): steps 1–3 are synchronous on the main actor, so values are committed before anything is queued. Steps 4–6 run on one serial chain (the `UserNotificationService` pattern). At most one run is in flight and one is pending: requests during a run coalesce into the pending one, which reads fresh inputs. The BG expiration cancels the chain. `RootView` keeps only `language` as a `.task(id:)` key; the config/prayer key is removed.

### 3.4 Notification scheduler

| Aspect | Target |
|---|---|
| Window | 7 days, enabled ∩ obligatory. ≤ 35 prayer requests. |
| **Window-ending notice** (REVIEW H3) | One extra request, id `prayer-reminder.window-end`, 30 min after the last scheduled reminder: "Prayer reminders are paused. Open Noor to keep them coming." Every refill pushes it forward, so a user who opens the app (or gets a BG run) never sees it. Total ≤ 36. |
| Clearing (REVIEW M12) | Remove only pending ids with the `prayer-reminder.` prefix. Other app notifications are left alone. |
| Inputs | `prayerPlace` + `storedCalculationConfig ?? .recommended`. Subtitle time formatted in the place zone. |
| Primary / backup | BG +24 h / launch, foreground, apply, language. |
| No position / not authorized | Clear prayer ids (unchanged). |

### 3.5 Monthly calendar month math

| Operation | Hijri month | Gregorian month |
|---|---|---|
| Days | `HijriCalendarService.monthGrid` (offset-aware) | `range(of: .day, in: .month)` |
| Row | `PrayerMonthDay(date, hijri, schedule?)`. `nil` → "—" | same |
| Next / prev | `HijriMonthKey.next/previous`, clamped to 1318…1500 (buttons disabled at the ends) | `date(byAdding: .month, ±1)` (Dec ↔ Jan rolls the year) |
| Toggle | Anchor = today if it is in the shown month, else the shown month's 1st → the month containing the anchor in the other calendar | same |
| Header (other calendar) | `DateRangeText`: "6 July – 4 August 2026"; both years when they differ | "16 Rajab – 14 Shaban 1447" (day-level, symmetric with the Gregorian side); both years when they differ |
| Calendars | Umm al-Qura and Gregorian, **both in the place zone**. Never `Calendar.current`. | |
| Digits / RTL | `DateRangeText` builds through `TimeFormattingService` (number system) and wraps the range in directional isolates. | |

---

## 4. Prayer Tracker removal checklist (R5)

| Area | Item |
|---|---|
| **Step 0: fixture first** (REVIEW H4) | **Before deleting anything**, add a test-support helper that writes an on-disk store with the current schema (incl. `PrayerCompletionRecord` rows), and commit the files as `ThawabForGodTests/Fixtures/PreTrackerRemoval/` (checkpointed sqlite, no `-wal`). After the removal, a test copies the fixture to a temp dir and opens it with the new `PersistenceController.schema`. If that fails, add `SchemaV1` (with a legacy `PrayerCompletionRecord`) / `SchemaV2` + `SchemaMigrationPlan` with a lightweight stage. No assumption either way. |
| **Delete** | `ThawabForGod/Core/PrayerTracker/` (5 files), `Features/Home/Views/Sections/PrayerTrackerSection.swift`, `ThawabForGodTests/PrayerTracker/` |
| **Persistence** | Remove `PrayerCompletionRecord.self` from `PersistenceController.schema` |
| **DI** (`AppContainer.swift`) | `prayerTrackerRepository`, `prayerTracker` (≈ l.89–90, 535–539); `tracker:` args ≈ l.669, 840, 862 |
| **Home** | `HomeViewModel` tracker members + `async let tracked`. `HomeView` `.prayerTracker` case. `HomeSectionKind.prayerTracker` (5 switch sites). Stored layouts self-heal (`HomeLayout` rule 3). |
| **Day sheet** | `tracker`, `record`, `streak`, `setCompleted`, `loadRecord`, `Standing.logged`, `TrackerHeader`, circles |
| **Menu bar** | `MenuBarPanelViewModel` tracker members; `MenuBarPanelView` ≈ l.169–176 + its shortcut |
| **Strings** | Delete `homeSectionPrayerTracker`, `prayerStreakLabel`, `menuBarLogPrayer`, `menuBarLoggedPrayer`. **Keep** `activityProgress` (used by `RecentActivitySection`). |
| **Tests** | `HomeCalendarCardTests` (l.36, 44, 58), `HomeLayoutTests` (l.102, 139, 252–258, 285, 296, 344), `PrayerTimesSheetViewModelTests` (l.149–157) |
| **Docs** | Tracker prose in `CLAUDE.md` (T15) |

---

## 5. Tasks

Legend: **[C]** Claude, **[X]** Codex. Every task ends with green iOS + macOS builds, its tests passing, and its box ticked. `AppContainer.swift` is shared: each task edits only its own factory functions.

| | # | Owner | Task | Files | Acceptance | Deps |
|---|---|---|---|---|---|---|
| ☑ | **T1** | [X] | Remove Prayer Tracker<br>Committed the pre-removal SQLite fixture with one completion row before deleting tracker code.<br>Removed tracker wiring and UI; the old store opens with the current schema in the migration test. | §4, **Step 0 first** | Fixture committed before deletion. The migration test opens it. `grep` finds no tracker symbols. | – |
| ☑ | **T2** | [C] | Adjustments + recommended default | `Shared/PrayerTimes/Domain/{CalculationConfig,SettingsStore+PrayerTimes,PrayerTimeAdjustments}.swift`, `Data/PrayerTimeEngine.swift`, `Shared/Settings/Domain/SettingsStore.swift`, tests | +1 on Fajr moves only Fajr by 60 s. Night follows adjusted Maghrib/Fajr. Clamp ±30. 0 removes the key. Unset → region recommendation. | – |
| ☑ | **T3** | [C] | Location source (manual vs automatic) | `PrayerLocation`, `ManualPlace`, `SettingsStore+PrayerTimes` (`prayerPlace`), `Shared/Settings/Domain/SettingsStore.swift` (+6 keys), `HomeViewModel.resolveLiveLocation`, `AppReminderInputs`, `NextPrayerTimeline` | Manual: Home, reminders and widget use the manual point and GPS never overrides it. `latitude`/`longitude` untouched. Automatic unchanged. Tests for both. | – |
| ☑ | **T16** | [C] | Offline city dataset | `Tools/CityBuilder/` (script + README), `Resources/Cities/offline-cities.json`, `Core/Location/{Domain,Data}/OfflineCity*`, Sources row (`AttributionSource`), onboarding switched to the dataset, tests | Schema §3.1. ~150–250 cities: capitals + ≥1M in OIC countries + major diaspora cities. EN + AR names (AR checked). IANA zone each. Source GeoNames (CC BY 4.0) credited in Settings → Sources. Tests: decodes, ids unique, zones valid, coordinates in range, AR/EN non-empty, lookup works offline. | – |
| ☑ | **T6** | [C] | Month math + `DateRangeText` | `PrayerMonth*`, `GetPrayerMonthUseCase`, `DateRangeText`, `Tests/PrayerTimes/PrayerMonthTests.swift` | Hijri 29/30. Hijri year rollover both ways. **Gregorian Dec→Jan and Jan→Dec.** **Feb 29 (2028).** **DST start/end month (rows on the local civil day).** **Toggle across an offset-shifted Hijri boundary (offset ±2).** Header shows both years when needed. Polar → `nil` row. Edge years disabled. Arabic-Indic digits + isolates in both header forms. | – |
| ☑ | **T7** | [X] | Localization keys<br>Added all 31 §5.1 keys with Arabic and English catalog values, including both format placeholders.<br>Added a built-bundle test for every new key and both languages; iOS and macOS builds pass. | `L10nKey.swift`, `Localizable.xcstrings` | §5.1 resolves AR + EN (catalog test). | – |
| ☑ | **T4** | [C] | Draft + apply + refresher | `PrayerSettings*`, `ApplyPrayerSettingsUseCase`, `PrayerSettingsViewModel`, `App/PrayerTimesRefresher.swift`, `RootView`, `AppContainer`, `CalculationSettings`, `ReminderPreferences` | Integration tests (`InMemorySettingsStore` + spies): Done writes only changed keys. Restore = D1 exactly. Dismiss writes nothing. Apply order 1→6 once. Widget reload after the reminder refresh. Concurrent apply + foreground + BG coalesce (≤ 2 runs, last one sees final values). After Done/Restore, `NextPrayerTimeline` built from the same store reflects the new values. | T2, T3 |
| ☑ | **T5** | [C] | Notifications + BG | `PrayerReminderPlanner`, `UserNotificationService`, `NotificationCenterClient` (+remove by ids), `BackgroundRefreshScheduler`, `Info.plist`, tests | ≤ 35 + 1 notice. Enabled-only replacement. Unrelated pending ids survive a refresh. Notice lands 30 min after the last reminder. **No-BG case:** planning from day 0 and never refilling leaves the notice as the final request. Built-plist test asserts `UIBackgroundModes ∋ fetch` (like `AppIconTests`). Device check with `_simulateLaunchForTaskWithIdentifier`. | T4 |
| ☑ | **T17** | [C] | Place time zone | `PrayerTimeEngine` / repository / use case (zone per call), `HijriDateService` zone, `LocalizationManager.timeString(_:in:)` + `TimeFormattingService`, `NextPrayerTimeline`, reminder content, `HomeViewModel` day checks | Cairo picked on a London device: Cairo's civil day and clock shown with a "Cairo time" caption. Reminders fire at the same absolute instants. Widget matches. Automatic mode byte-for-byte unchanged (existing tests green). | T3 |
| ☑ | **T8** | [X] | Today screen + push nav (no toolbar yet)<br>Replaced the day sheet and week picker with a place-zone Today page pushed from Home or a deep link.<br>Added VM tests for full day, missing night, and unavailable day; iOS and macOS builds pass. | `Features/PrayerTimes/Views/TodayPrayerTimesView.swift`, `TodayPrayerTimesViewModel.swift`, `HomeCoordinator(+View)`, `HomeView`, `NextPrayerCard` (**tap only**), `AppContainer+DeepLink`, `AppSectionView`; delete `PrayerTimesSheet.swift` | Card tap pushes. Gregorian + Hijri dates, city, 6 times, midnight, last third. **States:** night `nil` → night rows hidden with a note; whole day uncomputable → `.unavailable`. Deep link lands on Today. VM tests for all three states. | T1, T7, T17 |
| ☑ | **T11** | [C] | Location picker logic + map | `LocationPickerViewModel`, `MapLocationPicker`, `OfflineCityList`, auth observation, resolver returns zone | Online + authorized → map + current. Offline or denied → list. Live swap on reachability or auth change keeps the draft. Map pick resolves name + zone. Draft-only writes. Tests: denied→authorized, authorized→denied, online→offline. Mac sandbox map tiles verified (Risk 12). | T3, T16, T17 |
| ☑ | **T9** | [X] | Home card (R1)<br>Added the Hijri date, resolved city, and optional night times to the Home prayer card, with Arabic-Indic and RTL previews.<br>Added night and offline-city tests; Home view-model tests and iOS/macOS builds pass. | `NextPrayerCard` (after T8), `HomeViewModel.night` | Hijri date, city (manual name, else reverse geocode, else absent), night row. Night `nil` hidden. Uncomputable day keeps `.unavailable`. AR digits + RTL previews. | T2, T3, T7, T8, T17 |
| ☑ | **T10** | [X] | Prayer Settings sheet + Today's **Settings** button<br>Added a draft-bound four-section sheet, permission states, adjusted-time steppers, and Today’s Settings toolbar button.<br>Added permission previews and a draft-wiring test; focused tests and iOS/macOS builds pass. | `PrayerSettingsSheet` + sections, Today toolbar item, `HomeCoordinator.isShowingPrayerSettings`, `HomeCoordinatorView` | 4 sections bound to the T4 VM. Done / Restore (confirm) / Dismiss. ±1 steppers showing adjusted time (AR digits). Permission rows per §3.2. Previews per permission state. Mac sheet sized (explicit frame, as `PrayerTimesSheet` did). | T4, T7, T8, T11 |
| ☑ | **T12** | [X] | Month screen + Today's **Calendar** button<br>Added place-zone month rows, navigation, toggle, Today highlight and scroll, previews, and Settings dismissal refresh without replacing the Settings button.<br>Connected both range headers to TimeFormattingService's selected digits; focused VM and formatting tests pass, with iOS and macOS builds. | `PrayerMonthViewModel`, `PrayerMonthView`, `.prayerMonth` destination, Today toolbar item | Rows, today highlighted + scrolled to, prev/next, toggle, header. VM tests. Wire DateRangeText to TimeFormattingService's selected number system; test both headers with Arabic-Indic selected (REVIEW-T6 Medium). **After T10** (same toolbar and coordinator view). | T6, T7, T8, T10 |
| ☑ | **T13** | [X] | Settings tab cleanup<br>Replaced the two immediate-write screens with one Prayer times sheet entry on iOS and Mac, and removed RootView's legacy refresh trigger.<br>Deleted the four old files; focused tests verify one Done starts one refresh, and iOS/macOS builds pass. | `SettingsRoute`, `SettingsView`, `SettingsScreenModels`, `AppContainer`; delete the 4 old files | One "Prayer times" row presents the T10 sheet (iOS + Mac). No immediate-write path remains. Remove RootView's `legacySettingsKey` trigger; test that one Done runs the refresher once (REVIEW-T4 Medium 2). | T10 |
| ☑ | **T14** | [X] | UI smoke test<br>Added two iOS flows in screenshot mode: Home card → Today → Settings → Moonsighting method → Done → Home's next-prayer time changes, and Today → Calendar → next/previous → Gregorian/Hijri, checking the title each tap.<br>Added two `NextPrayerCard` identifiers (`home.nextPrayer`, `home.nextPrayer.time`); both tests pass on the iOS simulator, macOS builds. | `ThawabForGodUITests/PrayerTimes/PrayerTimesSmokeTests.swift` | iOS: Home → Today → Settings → change method → Done → the Home time label changed. State/widget assertions stay in T4/T5. Mac sheet behaviour on the manual checklist. | T10, T12 |
| ☑ | **T15** | [C] | Docs | `CLAUDE.md`, `L10nKey.swift`, `Localizable.xcstrings`, `AppQuickAction.swift` | New flow; tracker prose removed. Replace the stale week-strip and prayer-times deep-link sheet descriptions in `CLAUDE.md`. Rename the obsolete `prayerTimesSheetTitle` key used by the quick action to Today terminology, with Arabic and English catalog values. | all |

**Waves:** ① T1, T2, T3, T6, T7, T16 → ② T4, T17 → ③ T5, T8, T11 → ④ T9, T10 → ⑤ T12, T13 → ⑥ T14, T15.

### 5.0 Done

- **T6:** `PrayerMonth` + `GregorianMonthKey` (`Domain/Entities/PrayerMonth.swift`), `GetPrayerMonthUseCase` (`Domain/UseCase/`: rows, next/prev clamped to the Hijri table's years in both calendars, toggle anchored on today or the 1st) and `DateRangeText` (in `Shared/Calendar/Domain/` beside `HijriDateText`, not `PrayerTimes`: endpoints FSI-isolated, years ungrouped).
  23 tests in `PrayerMonthTests.swift` cover every T6 criterion. The full unit suite passes (1,369). iOS + macOS build clean. For T12: Gregorian month names come in as a `monthName` closure, and `TimeFormattingService` has no month formatter yet.

- **T2:** `PrayerTimeAdjustments` (5 prayers, ±30, sparse) in `CalculationConfig`, mapped to Adhan's `adjustments` (never `methodAdjustments`). Keys `adjustFajr`…`adjustIsha`; `SettingsStore.store(_:)` removes a key at 0. `effectiveCalculationConfig()` (stored choice per field, else `CalculationConfig.recommended`) now feeds reminders, the widget and `AppContainer`. `CalculationSettings.reset()` and the soon-deleted calculation screen's `hasChoices` follow it.
  17 tests (24 cases) in `PrayerTimeAdjustmentsTests.swift` (real Adhan + widget timeline). 3 `SettingsScreensTests` updated from `.default` to `.recommended()`. Full suite passes (1,371); iOS + macOS build clean.

- **T3:** `PrayerLocation` / `ManualPlace` / `PrayerPlace` (`Domain/Entities/`, `Equatable` not `Hashable` since `Coordinates` is). Six keys, where `locationMode` is `"manual"` or unset and `.automatic` removes all six. `SettingsStore.prayerLocation` / `store(_:)` / `prayerPlace`: manual wins with its zone, automatic = `bestKnownCoordinates` in the device zone. Widget, reminders and Home read it. Manual never asks CoreLocation and shows its stored name. Home now starts from `prayerPlace` (last fix before onboarding's) via `AppContainer`, matching the widget.
  19 tests in `PrayerLocationTests.swift` (store, place, widget timeline, `AppReminderInputs`, `HomeViewModel`). `latitude`/`longitude` are never written. Full suite passes (1,390); iOS + macOS build clean. Zones are carried but not yet used (T17). `ManualPlace.name` is optional for an unnamed map pick.

- **T16:** `Tools/CityBuilder` (Python, GeoNames CC BY 4.0, `data/selection.json` = OIC capitals + ≥1M, minus districts, plus 71 diaspora/PS extras, with hand-fixed EN/AR names) → `Resources/Cities/offline-cities.json`, 209 cities, id = `geonameid`, most populous first. `OfflineCity` + `OfflineCityRepositoring` (`city(id:)`, folded EN/AR `search`, `suggestions`, `preselected`) + `BundledOfflineCityRepository` in `Core/Location`, held by `AppContainer`. Onboarding's chips are now the region's largest cities (fallback: the old five). The enum and its 5 `city_*` strings are gone. Sources row `cities` (`licenceCCBY4` + change/unreviewed note).
  18 tests in `OfflineCityDatasetTests.swift` cover the acceptance list plus search and Arabic-script checks, and onboarding tests were moved to dataset ids. The Arabic names were checked by Claude, not yet by a native reviewer (README lists the shaky ones). Full suite passes (1,406); iOS + macOS build clean.

- **T4:** `PrayerSettings` (effective values) + `PrayerSettingsRepositoring` / `SettingsStorePrayerSettingsRepository` (diff save, `reset` = D1's 18 keys, all three value types) + `ApplyPrayerSettingsUseCase` (save → mirror `reload()`s → `HomeViewModel.reload(coordinates:)` / menu bar → refresher) + `PrayerSettingsViewModel` (draft, Done/Restore/Dismiss, `previewSchedule`) in `Features/PrayerTimes/`, **not `Shared/`**: no second process edits them, and the reminder keys are app-side. `App/PrayerTimesRefresher` (reminders → widgets → BG; one run in flight + one coalesced) replaces `refillReminders()`; the BG task and RootView (language `.task(id:)`, foreground) go through it. A temporary `legacySettingsKey` `onChange` stays until T13 deletes the two old screens.
  18 tests in `PrayerSettingsTests.swift`: diff writes, D1, dismiss, order 1→6, widgets after reminders, 4 overlapping requests → 2 runs with the last seeing the final value, and `NextPrayerTimeline` after Done/Restore. Full suite passes (1,429); iOS + macOS build clean. Foreground revalidation of auth/reachability (§3.2) is left to T10/T11's UI.

- **T17:** Zone per call alongside the zone-less forms, which are untouched so automatic is byte-for-byte (`PrayerTimeCalculating`/`Repositoring`/`GetPrayerScheduleUseCase` `…in:`, `HijriDateServicing` `…in:`, `TimeFormattingService`/`LocalizationManager` `timeString`/`dateString(_:in:)` with a lazily-built, locked per-zone formatter cache). Home (`timeZone`, `NextPrayerState.timeZone`, place-midnight `tick()`, `placeTimeCaptionName` → "Cairo time" only when the clocks differ), widget + menu bar (`NextPrayerSnapshot.Style.timeZone`), reminders (`ReminderInputs`/`PrayerReminder.timeZone` `nil` when automatic, payload `noor.reminder.timeZone` optional), settings preview and the month use case follow the place.
  28 tests in `PlaceTimeZoneTests.swift` (Cairo on a London device: day, clock, Hijri, caption, midnight, widget = Home, same trigger instants, payload back-compat). Full suite passes (1,459); iOS + macOS build clean. Left on the device zone: `PrayerTimesSheetViewModel` (T8 deletes it), the Hijri date widget and the moon card; the widget shows no caption.

- **T5:** 7-day window (≤ 35, clamp at 63) + the `prayer-reminder.window-end` notice 30 min after the latest reminder (`PrayerReminderPlanner.windowEnd(after:)`, `ReminderNoticeContent`, system layout, no category). Clearing is by id within `prayer-reminder.` (`ReminderIdentifier.isOwned`, `NotificationCenterClient.removePendingRequests(withIdentifiers:)`; remove-all is gone, so `cancelAll()` is `async`). `UIBackgroundModes = [fetch]` in the source plist; `BackgroundRefreshScheduler` docs the debugger launch.
  New tests: 7 in `UserNotificationServiceTests` (35 + 1, enabled-only replacement, unrelated ids survive refresh/denial/cancel, notice at +30 min, no-BG final request, refill pushes it forward, none when nothing planned), 6 in `ReminderWindowEndTests`, 2 built-plist in `BackgroundModesTests`; 10-day counts updated. Full suite passes (1,467); iOS + macOS build clean. **Not done:** the on-device `_simulateLaunchForTaskWithIdentifier` check (manual list).

- **T11:** `LocationPickerViewModel` computes map vs list from `authorization && isOnline` (both observable: `CoreLocationService` is now `@Observable` with `refreshAuthorization()` on `scenePhase == .active`), and writes city, map-pick and "use current" choices to the draft only. A map pick lands at once and gains the resolver's name and zone (`resolvedPlace(for:)`, the placemark's zone) unless a later choice superseded it. Views: `LocationPickerView` (switch + revalidation, previews per state and Arabic), `MapLocationPicker` (MapKit confined there), `OfflineCityList`.
  17 tests in `LocationPickerViewModelTests` (denied→authorized, authorized→denied, online→offline with the draft kept, observation through both inputs, draft-only writes, late lookup ignored). Full suite passes (1,484); iOS + macOS build clean. **Risk 12 open:** the signed Mac app is sandboxed with no `com.apple.security.network.client`, so map tiles and the geocoder have no network there; enabling Outgoing Connections is a Signing & Capabilities change left to the owner.

### 5.1 New strings (T7)

`todayPrayerTimesTitle`, `prayerSettingsTitle`, `prayerSettingsRestore`, `prayerSettingsRestoreConfirm`, `prayerSettingsLocationSection`, `locationPermissionOn`, `locationPermissionOff`, `locationDeniedAutomaticWarning`, `useCurrentLocation`, `pickOnMap`, `chooseCity`, `searchCities`, `offlineCityHint`, `placeTimeCaption` (format `%@`), `prayerSettingsCalculationSection`, `asrMethodLabel`, `adjustmentsSection`, `adjustmentMinutes` (format `%@`), `notificationsSection`, `notificationsOn`, `notificationsOff`, `allowNotifications`, `openSystemSettings`, `reminderWindowEndTitle`, `reminderWindowEndBody`, `prayerMonthTitle`, `hijriMonthOption`, `gregorianMonthOption`, `previousMonthAction`, `nextMonthAction`, `nightUnavailableNote`. City names come from the T16 dataset, not the catalog. Reused: `doneAction`, `madhab*`, `middleOfNightLabel`, `lastThirdOfNightLabel`, `prayer*`, `hijriMonth*`, `prayerTimesUnavailable`.

---

- **T15:** `CLAUDE.md` now describes the new flow (Home card → Today push; Today's Calendar → month and Settings → draft sheet with Done / Restore / Cancel; place + zone; 7-day window, window-ending notice, scoped clearing; `PrayerTimesRefresher` and BG refresh). Tracker, week-strip, day-sheet and menu-bar "log" prose removed. Keys renamed `todayQuickActionTitle` and `todayPrayerTimesHint` (values unchanged). `STATUS.md` brought to its final state.
  macOS + iOS build clean. PrayerTimes, Notifications, Location, DeepLink and Widgets suites pass (362) with `-testLanguage en`, as do both `PrayerTimesSmokeTests`. One caption test depends on the simulator's language (STATUS). Open: REVIEW-C's Mac network entitlement.

## 6. Risks and test plan

### 6.1 Risks

| # | Risk | Mitigation |
|---|---|---|
| 1 | `stash@{0}` reorganises `Shared/PrayerTimes/Domain` and edits `AppContainer`/`RootView`. | Land or rebase onboarding-migration **before wave ②**. |
| 2 | Dropping `PrayerCompletionRecord` fails the store open → `fatalError`. | §4 Step 0 fixture + test; versioned schema if needed. |
| 3 | BG refresh may never run (iOS platform limit against R3.1). | Daily request, launch/foreground refill, window-ending notice (§3.4). |
| 4 | GPS overrides a manual city. | T3 `prayerPlace` for all consumers. |
| 5 | Overlapping refills. | Serialized, coalescing refresher (§3.3). |
| 6 | Distant manual city on the wrong civil day or clock. | D6 / T17. |
| 7 | High latitude: `nil` schedule or night. | Today, Home and month states tested (T6, T8, T9). |
| 8 | DST in the window or month. | Calendar-component triggers; T6 DST test. |
| 9 | Hijri offset ±2 shifts bounds. | Offset-aware services; T6 boundary toggle test. |
| 10 | RTL / Arabic-Indic digits in ranges and adjusted times. | `DateRangeText` + isolates; T6 tests; T10 previews. |
| 11 | Auth or reachability flips while the sheet is up. | §3.2 revalidation; T11 tests. |
| 12 | MapKit tiles on the sandboxed Mac (`ENABLE_APP_SANDBOX = YES`, no outgoing-connections setting). | Verify in T11; enable through Xcode Signing & Capabilities if needed. |
| 13 | City dataset licence or Arabic-name accuracy. | T16: CC BY credit in Sources; AR names reviewed before ship (the same standard as the corpus README warnings). |

### 6.2 Test plan

| Level | What | Task |
|---|---|---|
| Unit: engine | Adjustments per prayer, night follows, clamp, place zone civil day | T2, T17 |
| Unit: location | Manual vs automatic across Home, reminders, widget timeline | T3 |
| Unit: dataset | Decode, uniqueness, zones, ranges, names | T16 |
| Integration: settings | Diff save, Restore = D1, dismiss no-op, apply order, coalescing, widget timeline from the App Group store | T4 |
| Unit: reminders | 7-day count, enabled-only, notice placement, scoped clearing, no-BG final state, built plist `fetch` | T5 |
| Unit: month | §T6 acceptance list | T6 |
| Unit: VMs | Today states, picker transitions, month VM | T8, T11, T12 |
| Migration | Pre-removal fixture opens | T1 |
| Strings | Catalog AR/EN | T7 |
| UI smoke | Home → Today → Settings → Done | T14 |
| Manual (device / Mac) | BG via debugger; notification with the app killed; widget after Done; airplane-mode picker; Arabic + Arabic-Indic pass; Mac sheet + map | T5, T10, T11 |

---

## 7. Review resolution (`REVIEW.md`)

| # | Sev | Item | Verdict | Reason / where |
|---|---|---|---|---|
| 1 | High | Restore keeps onboarding coordinates | **Accepted (partly)** | Restore scope is now exact (D1). Manual picks use separate `manual*` keys, so Restore cannot keep a manual city; onboarding's pair stays as the first-run answer and no-GPS fallback, not a prayer setting. Tested in T4. |
| 2 | High | Manual city computed in the device time zone | **Accepted** | A place carries its zone (D6); new task T17. Constraining to the device zone would make the offline list useless for travellers. |
| 3 | High | 7 days + BG cannot guarantee continuity | **Accepted** | The limit is stated in §2. Window-ending notice added as the user-visible fallback (§3.4); no-BG test in T5. |
| 4 | High | Migration test cannot build an old store after deletion | **Accepted** | §4 Step 0: commit the fixture before removal; versioned schema only if the fixture test fails. |
| 5 | High | T8 promises toolbar destinations it doesn't depend on; T9 deps; shared-file edits | **Accepted** | T8 has no toolbar. T10 adds Settings and T12 adds Calendar (T12 after T10). T9 depends on T2, T3, T8, T17 and edits `NextPrayerCard` after T8. |
| 6 | Med | No task for the city dataset | **Accepted** | New T16 with schema, source, licence credit, AR/EN names and tests. T11 depends on it. |
| 7 | Med | Sunrise adjustable? ±30 rationale | **Accepted** | Sunrise excluded (it is not a prayer). ±30 rationale in D8. |
| 8 | Med | No resume path after system Settings or auth change | **Accepted** | §3.2 revalidation rules; transition tests in T11. |
| 9 | Med | Refresher overlap and ordering | **Accepted** | §3.3: one serial, coalescing chain; widget reload and BG booking after completion; concurrency test in T4. |
| 10 | Med | Month edge cases missing | **Accepted** | Dec↔Jan, Feb 29, DST, and an offset boundary toggle added to T6. |
| 11 | Med | Polar Today/Home states; RTL; `GregorianMonthSpan` formats months only | **Accepted** | States in T8/T9 acceptance; new `DateRangeText` (T6) replaces reusing `GregorianMonthSpan`; digit tests in T6, previews in T10. |
| 12 | Med | `removeAllPendingRequests()` would erase unrelated notifications | **Accepted** | Scoped clearing by `prayer-reminder.` prefix (§3.4, T5). The cap is ≤ 36 with the notice. |
| 13 | Low | `SettingsKey` file misnamed | **Accepted** | T2/T3 name `Shared/Settings/Domain/SettingsStore.swift`. |
| 14 | Low | Verify `fetch` in the built plist | **Accepted** | `GENERATE_INFOPLIST_FILE = YES` merges with the source plist; a built-plist test in T5. |
| 15 | Low | T14 too large | **Accepted** | T14 is a single smoke flow. State and widget assertions moved to T4/T5 integration tests; Mac sheet on the manual list. |

None rejected. Net change: two new tasks (**T16** dataset, **T17** place time zone), wave plan re-ordered, D1/D6 rewritten, D8 added.
