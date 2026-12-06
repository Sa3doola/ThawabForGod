# Onboarding migration plan: AnimationOnboarding → Noor (ThawabForGod)

Status: **decisions locked 2026-10-22** (v2: three phases). All questions resolved. Next: O0.
Source (read-only reference): `~/Desktop/Work/iOS Career/AnimationOnboarding`.
Target: this repo, branch `onboarding-migration`.

Goal: replace today's plain four-step onboarding (`Features/Onboarding`) with a cinematic, **data-driven** first run on iPhone, iPad and Mac. It tours every feature on a device mockup that can zoom and pan to **any rect or corner** of a real screenshot. It asks for location and notifications, and lets the user pick language, digits, theme, accent, app icon, reading style and reminders, each previewed **live inside the device frame**. Like the Quran work, this is **a port, not a copy**: the kit is rewritten to `CLAUDE.md` rules.

---

## 0. What exists today

| | Noor `Features/Onboarding` | AnimationOnboarding kit |
|---|---|---|
| Flow | `welcome → location → notifications → method → done`. `switch` in `OnboardingContainerView`. | Paged items. `OnboardingFlow` owns the index, swipe, arrow keys and haptics. |
| Look | Symbol + title + body (`OnboardingScaffold`), dots. | iPhone / iPad / Mac device mockups, zoom per page, blur-pulse, text pager, glass buttons. |
| State | `OnboardingViewModel` + `OnboardingCoordinator` + `CompleteOnboardingUseCase`. Writes **only** method, madhab, coordinates, `onboardingCompleted`. | `OnboardingStore` on `UserDefaults` with a `version` (re-show after updates). |
| Content | Hard-coded steps. | `OnboardingItem` (title, subtitle, screenshot, `OnboardingZoom(scale, anchor)`), per platform in `OnboardingContent`. |
| Good to keep | Permission outcomes (`skipped` ≠ `denied`), manual coordinates fallback, "write only what was asked", TipKit donation, flag-written-last contract. | Flow/context split, `OnboardingDeviceFrame<Screen>`, Reduce Motion handling, RTL-aware swipe and arrows, iPad backdrop blur, Mac floating window. |

### Rule violations in the kit that the port must fix

| # | In the kit | Breaks | Fix |
|---|---|---|---|
| K1 | `.buttonStyle(.glassProminent / .glass)`, `ConcentricRectangle` (iOS/macOS 26) | Deployment target iOS 17 / macOS 15 | `if #available(iOS 26, macOS 26, *)` inside one `OnboardingButtonStyle` modifier, falling back to `.borderedProminent` / `.bordered`. `ConcentricRectangle` → `UnevenRoundedRectangle`. |
| K2 | `.blue`, `.gray`, `.black`, `Color(red:…)`, `.font(.largeTitle)` | Theming rule | `theme.accent`, new colour sets `DeviceBezel`, `DeviceBezelEdge`, `MacAluminum` via `AppColor`; `.appFont(_:weight:)`. |
| K3 | `LocalizedStringResource` copy, `"Page \(i) of \(n)"`, `"Close"`, `"Back"` | L10n rule + numbers rule | `L10nKey` cases (ar + en), numbers via `l10n.string(_ value:)`. |
| K4 | `OnboardingStore` writes `UserDefaults` directly | Single settings path | `SettingsKey.onboardingSeenVersion` through `SettingsStore` (see §3.4). |
| K5 | `UIDevice.current.userInterfaceIdiom` picks the layout | Width ≠ platform rule | **Content** by idiom (phone vs pad screenshots), **layout** by `horizontalSizeClass` (iPad in Slide Over gets the phone layout with pad screenshots). |
| K6 | `TextPager` / `ScreenshotPager` offset `page - index` | RTL | Multiply the offset by `layoutDirection == .rightToLeft ? -1 : 1` (swipe and arrows are already flipped). |
| K7 | Mac window scene declared in `MyApp` | Composition root | Declared in `ThawabForGodApp`, opened from `RootView`'s `.onboarding` branch. |

---

## 1. Decisions (locked 2026-10-22)

| # | Decision |
|---|---|
| **D1 Shape** | **Three phases, in this order:** **① Settings** (language & format, theme & appearance) → **② Permissions** (location, notifications, login item on Mac) → **③ Features** (Mushaf, Quran, Hadith, Islamic calendar & moon, Adhkar, widgets on Lock Screen and Home Screen). Opened by a short Welcome, closed by a Ready hand-off. Every step is skippable; no permission is load-bearing. |
| **D2 Content is data** | One file, `OnboardingCatalog+Noor.swift`, lists the pages of each phase per platform. Add, remove, reorder or re-aim a zoom in one line. Swift, not JSON, so copy stays `L10nKey`. |
| **D3 What the device frame shows** | **Settings phase: live previews** (real components re-render as the user picks). **Permissions phase: screenshots** (notifications → the Reminders settings screen; location → Home, then the prayer times view). **Features phase: screenshots + camera**, except widgets, which are **rendered live** inside a Lock Screen / Home Screen mockup (always in the right language, theme and the user's real times). |
| **D4 Language** | Stays system-owned (`CLAUDE.md`: no `SettingsKey.language`, no in-app switcher). Two cards, العربية / English. Picking the other one explains the relaunch and opens the app's Settings page; on Mac it shows the System Settings path. Onboarding **resumes on the same step** after relaunch. |
| **D5 Write only touched choices** | The draft tracks what the user changed; `CompleteOnboardingUseCase` persists only that, through the owning managers. Untouched = keep following the device. |
| **D6 Mac uses both presentations, by phase** | **Settings + Permissions run inside the main window** (forms need room, and the system's notification and login-item prompts belong to the app window). **Features run in the floating, borderless MacBook window** from the kit, over a calm main window. (Confirmed by Saad.) |
| **D7 Offline cities** | Location's fallback is a bundled list, no network: **Cairo, Alexandria, Makkah, Madinah, Riyadh** (names as `L10nKey`, coordinates in Domain, preselected by region). "Other" opens today's latitude/longitude form. |
| **D8 Versioned** | `onboardingSeenVersion` replaces the bool. A later bump shows a short **What's New** run (Features pages tagged `since: N`). Settings → About gets **Replay welcome tour**. |
| **D9 Screenshots** | Generated by a UI test + script, never by hand: iPhone, iPad, Mac × ar/en × light/dark, stored as localized + appearance + idiom variants in one imageset per page. Budget ≤ 8 MB after thinning. |

---

## 2. The experience: built to be loved on the first visit

Motion vocabulary, used everywhere: **camera** (the device glides and zooms to any rect or corner), **blur-pulse** on page change, **spotlight** (dim everything except one spot, with a soft ring), **theme ripple** (the new theme spreads as a circle from the tapped swatch), **numeric roll** (times and digits roll when they change), a **phase rail** (three glowing segments, Settings · Permissions · Features, that fill as the user moves). Under Reduce Motion it all becomes simple cross-fades.

### Welcome (≈ 3 s)
`DayRampBackground` paints the sky for the user's real time of day (dawn, noon, dusk, night). `GirihMotif` draws itself in, the Noor mark and «السلام عليكم» / "Peace be upon you" fade up, and the offline and privacy promises appear as two chips. *Let's set up Noor*.

### Phase ① Settings: live previews
The device frame shows a **live mini Home** (`NextPrayerCard` + today's prayer list + Hijri date) with sample times, so each choice changes something the user can see.

| Step | Choices | What moves in the frame |
|---|---|---|
| **1. Language & format** | Language cards (D4); digits `NumberSystem` (٠١٢ / 012); clock `ClockFormat` (12h / 24h / system) | The card's times and Hijri date **roll** into the new digits and hour cycle; on a language tap the whole mini Home mirrors into a preview of the other direction before the relaunch explanation appears. |
| **2. Theme & appearance** | Appearance (system / light / dark), accent (amber, emerald, sapphire, rose), app icon on iOS (Default, Green, Sand, Night) | **Theme ripple** from the tapped swatch across the frame and the screen behind it; the chosen icon tile hops onto a tiny Home Screen dock. |

### Phase ② Permissions: screenshots that explain *why*
| Step | Frame | Flow |
|---|---|---|
| **3. Location** | Camera starts on the **Home** screenshot, focused on the next-prayer card, then glides (a second stop) to the **prayer times view**. | *Allow*: once granted, a chip with the resolved city lands on the card with a check. Denied or skipped: the **city picker** slides up (Cairo, Alexandria, Makkah, Madinah, Riyadh, Other → coordinates). Then the calculation method row (preselected by region, as today) with madhab. |
| **4. Notifications** | **Reminders settings** screenshot, spotlight on the per-prayer toggles. | A reminder banner drops in from the top of the device with the user's *next* prayer name. *Allow*: banner settles, check. Denied: honest "you can turn this on later in Settings". |
| **5. Open at login** *(Mac only)* | Camera to the **menu bar** corner of the Mac screenshot (`.corner(.topTrailing)`), spotlight on Noor's menu bar item. | Toggle through the existing `LaunchAtLoginServicing` (`SMAppServiceLaunchAtLogin`). Off by default; written only if touched. |

### Phase ③ Features: the showcase
Screenshots in the device mockup, each page with 1–3 camera stops. On Mac this phase moves to the floating MacBook window (D6).

| Page | Camera stops | iPhone | iPad | Mac |
|---|---|---|---|---|
| **Mushaf** | full printed page → zoom to one line → spotlight on the ayah panel | ✓ | ✓ (spread) | ✓ (spread) |
| **Quran** | separated mode → translation under ayah → tafsir panel | ✓ | ✓ | ✓ |
| **Hadith** | search field → a result | ✓ | ✓ | ✓ |
| **Islamic calendar & moon** | 3D moon (spotlight) → month grid with event dots | ✓ | ✓ | ✓ |
| **Adhkar** | "Every day" list → counter | ✓ | ✓ | ✓ |
| **Widgets** | **live** Lock Screen mockup (Next Prayer + Hijri date + Countdown, real times) → camera pulls back to a **live** Home Screen (Ayah of the Day, Continue Reading, All Prayers) | ✓ | ✓ | ✓ (desktop widgets; no Lock Screen page) |

### Ready
A summary card of the user's choices (language, digits, theme, city, reminders on or off), each with *Edit*, which flies the camera back to that step. *Start*: the device frame scales to fill the screen and dissolves into the real `MainInterfaceView`, with a success haptic on iOS. On Mac the floating window shrinks into the main window.

---

## 3. Architecture

### 3.1 Folders (Clean Architecture, MVVM-C)
```
Features/Onboarding/
  Domain/
    OnboardingPage.swift          id, kind, since(version), platforms
    OnboardingPhase.swift         .settings | .permissions | .features
    OnboardingPageKind.swift      .welcome | .languageFormat | .theme | .location | .notifications
                                  | .loginItem | .feature(FeaturePage) | .widgets | .ready
    OfflineCity.swift             Cairo, Alexandria, Makkah, Madinah, Riyadh (coordinates + L10nKey)
    OnboardingFocus.swift         camera: .none | .rect(UnitRect) | .corner(UnitPoint, scale) | stops([Stop])
    OnboardingCatalog.swift       protocol + `pages(for: OnboardingPlatform, seenVersion:)`
    OnboardingDraft.swift         optional fields + `touched: Set<Field>`
    OnboardingState.swift         (kept) + draft + resume step
    CompleteOnboardingUseCase.swift   (extended: writes only touched fields)
    OnboardingRepositoring.swift  (extended: seenVersion, resumeStep)
  Data/
    OnboardingRepository.swift    SettingsStore-backed; migrates old bool → version 1
    OnboardingCatalog+Noor.swift  THE editable file (pages, copy keys, screenshots, focus)
  Kit/                            ported from AnimationOnboarding, rules-clean
    OnboardingFlow.swift, OnboardingContext.swift
    OnboardingDeviceFrame.swift, MacBookFrame.swift
    OnboardingScreenshotPager.swift, OnboardingTextPager.swift
    OnboardingCamera.swift        focus → transform, spotlight, stops (keyframes)
    OnboardingButtons.swift, OnboardingPageIndicator.swift
    ThemeRipple.swift
  Layouts/
    OnboardingPhoneLayout.swift, OnboardingPadLayout.swift, OnboardingMacLayout.swift
    OnboardingMacWindow.swift     (#if os(macOS))
  Steps/                          one leaf view per interactive kind (panel side)
  Live/                           live device-frame screens (frame side)
    LiveHomeMini.swift            settings phase
    LiveLockScreen.swift, LiveHomeScreen.swift   widgets page (renders the real widget content views)
  OnboardingViewModel.swift       (extended)
  OnboardingCoordinator.swift     (extended: jump(to:), resume)
  Debug/
    OnboardingFocusEditor.swift   DEBUG only (§3.3)
    OnboardingLaunchOptions.swift DEBUG only, mirrors QuranLaunchOptions
```
Domain stays pure Swift: `UnitRect` is a small value type of four `Double`s rather than `CGRect`, and screenshots are named by `OnboardingScreenshotID` (a string), resolved to `Image` only in the Kit.

### 3.2 Camera: "animate to any frame or corner"
`OnboardingFocus` replaces `OnboardingZoom(scale, anchor)`:
```swift
enum OnboardingFocus {
    case none
    case rect(UnitRect, padding: Double = 0.04, spotlight: Bool = false)  // fit this rect
    case corner(UnitPoint, scale: Double)                                  // any corner/point
    case stops([Stop])                                                     // camera path
    struct Stop { var focus: OnboardingFocus; var hold: Duration }
}
```
- **Transform, not anchor.** For a rect with centre `c` and size `w×h`: `s = min(1/(w+2p), 1/(h+2p), maxScale)`. Then `scaleEffect(s)` + `offset((0.5 − c) · size · s)`, clamped so the screen edge never enters the frame. Scale + offset are both animatable, so any rect or corner works and stops can run in a `keyframeAnimator`.
- **Where the zoom happens** stays a layout choice (from the kit). iPhone and Mac scale the whole device; iPad zooms inside the screen.
- **Spotlight.** Optional dim outside the rect with an even-odd mask and a soft pulsing ring, for "look here" moments (Qibla needle, ayah panel).
- **Reduce Motion.** Focus collapses to `.none`; stops become a single cross-fade.

### 3.3 Making it editable
- **Content:** edit `OnboardingCatalog+Noor.swift` only. Example entry:
  ```swift
  .feature(.init(id: "mushaf", phase: .features, title: .onboardingMushafTitle, body: .onboardingMushafBody,
              screenshot: "onboarding-mushaf",
              focus: .stops([.init(focus: .rect(.init(x: 0.05, y: 0.18, w: 0.9, h: 0.45)), hold: .seconds(1.2)),
                             .init(focus: .rect(.init(x: 0.0, y: 0.62, w: 1, h: 0.38), spotlight: true), hold: .seconds(1.5))])),
        platforms: .all, since: 1)
  ```
- **Focus editor (DEBUG):** launch with `-onboardingFocusEditor <pageID>`. Drag a rectangle on the screenshot inside the real device frame and the camera plays it live. *Copy* puts the `.rect(...)` literal on the pasteboard. That is how zoom targets get tuned per device without guessing numbers.
- **Look:** `OnboardingConfiguration` (from the kit) stays as an `@Entry` environment value for animation curves, swipe, haptics, skip and dismiss. Colours come from `Theme`, never from the configuration.

### 3.4 Persistence (all through `SettingsStore`)
| Key | Kind | Notes |
|---|---|---|
| `onboardingSeenVersion` (new, double) | flow state | Replaces `onboardingCompleted`. One-time migration: `true` → 1. Still written **last**. |
| `onboardingResumePage` (new, string) | flow cache | Set only when the user leaves for system Settings (language). Cleared on finish. Documented in `SettingsKey` as a cache the user never chose, like `lastKnownLatitude`. |
| method, madhab, lat/long | answer | As today. |
| accentPalette, appearance, numberSystem, clockFormat | answer **only if touched** | Through `ThemeManager` / `LocalizationManager`. |
| reminder prayers, app icon, launch at login (Mac) | answer **only if touched** | Through `ReminderPreferences`, `AppIconSwitching`, `LaunchAtLoginServicing`. |
| chosen offline city | answer | Written as latitude/longitude, like manual entry. |

`AppRouter(hasCompletedOnboarding:)` becomes `AppRouter(onboarding: OnboardingRouteDecision)`: `.full`, `.whatsNew(fromVersion:)` or `.none`.

### 3.5 Live previews in the frame
**Widgets need one move first:** the prayer widget content views (`NoorWidgets/Views/NextPrayer`, `Countdown`, `HijriDate`, `AllPrayers`) move their *content* into `Shared/Widgets/UI`, as the Quran widgets already do, so the app can draw them inside the Lock Screen and Home Screen mockups. The widget extension keeps only its `TimelineProvider`s and configuration.

Live screens are the real components fed by an **in-memory preview container** (`InMemorySettingsStore`, `PersistenceController(inMemory:)`, the draft's choices), wrapped in `.themed(...)` with a *draft* `ThemeManager`. Nothing is written until Ready. They are scaled down with `scaleEffect` from a fixed design size (the device's point size), so they look exactly like the screenshot pages beside them.

---

## 4. Screenshot pipeline (iPhone, iPad, Mac)

1. **Deterministic launch, DEBUG only** (`OnboardingLaunchOptions`, like `QuranLaunchOptions`): `-screenshotMode` injects a fixed `ClockService` date: **Friday 2026-03-06, about 17 Ramadan 1447**, a near-full moon (confirm the Hijri day with the app's own calendar engine and its offset), fixed coordinates (Makkah), seeded in-memory bookmarks / recent activity / tracker, and skips onboarding. Status bar: `xcrun simctl status_bar <udid> override --time 9:41 --batteryState charged --batteryLevel 100`.
2. **`ThawabForGodUITests/Onboarding/OnboardingScreenshotTests.swift`** captures exactly the pages the catalog names: **Home, Prayer times, Reminders settings** (permissions), **Mushaf, Quran separated + tafsir, Hadith, Calendar & moon, Adhkar** (features), and on Mac also the **menu bar**. It opens each through existing `noor://` deep links and saves `<device>/<lang>/<appearance>/<pageID>.png` when `TEST_RUNNER_ONBOARDING_SCREENSHOT_DIR` is set (same pattern as `QuranScreenshotTests`). The Mac test captures the window only.
3. **`Tools/OnboardingShots/run.sh`** loops: iPhone 17 Pro, iPad Pro 13" (M5), macOS × `-AppleLanguages (ar)` / `(en)` × `simctl ui appearance light/dark` (Mac: `-appearance dark` launch option through `ThemeManager`).
4. **`Tools/OnboardingShots/import_assets.py`** resizes (phone to 50%, pad 40%, mac 50%), encodes HEIC/JPEG and writes **one imageset per page** with localization (ar/en), luminosity (any/dark) and idiom (iphone/ipad/mac) variants into `Resources/Assets.xcassets/Onboarding/`. App thinning ships only the device's idiom. It prints the size report and **fails above 8 MB**.
5. **Mac backdrop.** No wallpaper image. The window screenshot sits on a SwiftUI `DayRampBackground` "desktop" inside the MacBook frame, which also avoids wallpaper licensing.
6. Re-run whenever a tour screen's UI changes. The raw PNGs are git-ignored; only the imported imagesets are committed.

---

## 5. Milestones

Each milestone is one Claude Code run that stops for review: builds clean (warnings = failures) on the **iOS simulator and macOS**, tests green, one commit per task (`Onboarding Ox.y: …`). Use the existing subagents (`feature-implementer`, `l10n-porter`, `ui-test-writer`, `rules-checker`). The main session builds, tests and commits.

| # | Milestone | Tasks | Done when |
|---|---|---|---|
| **O0** | Prep | Branch `onboarding-migration`. Kit copied in a scratch commit for diffing, removed in O1. | Builds |
| **O1** | Kit port | Fix K1–K7. Flow/context, device frames (iPhone, iPad, MacBook), pagers, indicator, buttons, phase rail, three layouts. | Previews render: 3 devices × ar/en × light/dark × Reduce Motion |
| **O2** | Camera | `OnboardingFocus` (rect, corner, stops, spotlight, clamp) + focus-math unit tests + DEBUG focus editor. | Tests green; editor copies a working literal |
| **O3** | Domain + flow | Phases, page kinds, catalog, draft (`touched`), offline cities, version + resume keys and migration, `AppRouter` decision, coordinator `jump(to:)`. Today's behaviour kept (skipped ≠ denied, manual coordinates, flag last, TipKit). | Step-machine and use-case tests green |
| **O4** | Phase ① Settings | `LiveHomeMini`, Language & format step (relaunch + resume), Theme & appearance step (ripple, icon). | Choosing nothing writes nothing (test); each choice lands in its owner (tests) |
| **O5** | Screenshots | Launch options, `OnboardingScreenshotTests`, `run.sh`, `import_assets.py`, size report. | All variants imported, ≤ 8 MB |
| **O6** | Phase ② Permissions | Location (Home → prayer times camera, city picker, method), Notifications (Reminders screenshot, banner drop), Mac login item. | Grant / deny / skip paths each reach Features (UI tests) |
| **O7** | Phase ③ Features | Move prayer widget content to `Shared/Widgets/UI`; `LiveLockScreen` / `LiveHomeScreen`; the five feature pages tuned with the focus editor; copy as `L10nKey` (ar + en). Mac floating window for this phase. | Reviewed on iPhone SE, iPhone 17 Pro, iPad (both orientations), Mac |
| **O8** | Ready + cleanup | Summary with Edit jumps, zoom-into-app hand-off, Replay tour + What's New. Delete old step views; update `CLAUDE.md`, `ARCHITECTURE.md`, `README.md`. | UI tests: skip-all, full run, Arabic, Reduce Motion, relaunch-resume, Mac window hand-off; `rules-checker` clean |

Rough effort: **7–9 sessions.**

---

## 6. Tests
- **Unit (Swift Testing):** focus math; catalog filtering by platform and `since`; draft `touched` tracking; `CompleteOnboardingUseCase` writes only touched keys and the version **last**; bool → version migration; resume page set and cleared; permission outcomes unchanged from today.
- **UI (XCTest):** skip everything → Home; full run with permissions mocked; Arabic run (pager direction, swipe direction); Reduce Motion run; language step → relaunch → resumes on the same step; Mac window opens, closes, and the main window becomes interactive.
- **Both-languages test** already guards every new `L10nKey`.

## 7. Open questions
None. Mac split confirmed; screenshot day set to Friday 2026-03-06, about 17 Ramadan 1447 (§4), change it in `OnboardingLaunchOptions` if needed.
