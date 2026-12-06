# Onboarding migration — night log

Branch `onboarding-migration`, never pushed. One commit per task (`Onboarding Ox.y: …`). Every
task: iOS simulator + macOS builds clean (warnings = failures), unit tests green, `rules-checker`
on the staged diff. Decisions taken without waiting are marked **Decided** with the reason, so
they can be reversed in the morning.

Environment notes, for every milestone below:
- **No `iPhone 17` simulator on this Mac.** Every iOS build and test used `iPhone 18 Pro`
  (booted). CLAUDE.md's commands name iPhone 17; nothing else changes.
- `.gitignore` had an uncommitted line (`overnight-console.log`) that isn't mine. Left
  unstaged and untouched.
- `docs/onboarding-migration/` and `ONBOARDING_MIGRATION_PLAN.md` are untracked, as I found them.
  This log lives there too and is **not committed**.

---

## O0 + O1 — kit port

| Task | Commit | What |
|---|---|---|
| O0 | `351e4e3` | Branch + `_KitReference/` (`.swift.txt`, out of the build). |
| O1.1 | `e8e04a8` | `OnboardingConfiguration` (`@Entry`), `OnboardingContext`, `OnboardingFlow`, generic over `OnboardingFlowPage`; index is a **binding** owned by the caller. |
| O1.2 | `3d46a6e` | Device frames, MacBook (no `ConcentricRectangle`), pagers, indicator, glass/bordered `onboardingButtonStyle`, phase rail + `OnboardingPhase.progress` (6 tests); `DeviceBezel` / `DeviceBezelEdge` / `MacAluminum` via `AppColor` → `Theme`. |
| O1.3 | `1544aba` | Phone, pad, Mac layouts; `OnboardingLayoutView` picks layout by size class, content by device. |
| O1.4 | `4368312` | Previews (3 layouts × en/ar × light/dark + Reduce Motion, iPad both orientations, iPad-in-Slide-Over), mock screenshots in `Assets.xcassets/Onboarding/Preview/`, `_KitReference/` deleted. |

### Decided

1. **K6 was wrong; the pager offsets are *not* flipped.** The plan said `offset(x:)` needs
   `× −1` in right-to-left. Measured on the simulator (`ImageRenderer` and a hosted window):
   SwiftUI already mirrors a horizontal `offset` and `visualEffect` offset under RTL (+100 from
   leading in a 400-pt frame → x = 280). The kit's `page − index` was already right; flipping it
   made Arabic pages slide in against the swipe. Removed in O1.4, with the measurement in the
   doc comment. *Not* verified: whether `DragGesture.translation` is also mirrored (the kit flips
   it, and I kept that). It's on the device checklist.
2. **`#if os` lives only in `*+Platform.swift` / `Core/Platform`.** `rules-checker` rule 8 flagged
   the inline iOS swipe in O1.1 (CLAUDE.md allows inline, the checker doesn't). Moved the swipe
   to `OnboardingFlow+Platform.swift`, added `DeviceKind.isMac`, and put the size-class picker in
   `OnboardingLayout+Platform.swift`. Costs nothing, and keeps the checker useful.
3. **Reduce Motion override = `OnboardingConfiguration.reducesMotion`.** `accessibilityReduceMotion`
   is read-only in the environment, so previews couldn't reach that path. The flag can only add
   reduction (ORed with the system). The O8 Reduce Motion UI test can use it.
4. **Preview copy reuses existing keys** (Welcome, Offline, Prayer Times, Quran, Adhkar + bodies),
   so O1 added only six real strings and no preview-only ones.
5. **Colour sets in `SharedAssets.xcassets/Colors`**, next to the other `Theme` colours, so `Theme`
   resolves the same in every process. ~1 KB.
6. **Mac layout: phase rail below the title**, not above. Above, it sat in the copy panel's
   transparent fade, on top of the zoomed MacBook (seen in a render).

### Decision for Saad

- **The nine mock screenshots ship in the app bundle (~6.5 MB of PNG/JPEG)** until O5 replaces
  them, because the prompt put them in `Resources/Assets.xcassets`. **Recommendation:** fine for
  a branch that won't ship before O5. O5's importer should delete `Onboarding/Preview/`, or move it
  to a Development Assets folder if previews still need it.
- **Provenance of the three `*-quran` mock screenshots.** `rules-checker` asked whether they could
  be QUL-derived. I looked at all three: they show the surah *list* from the app's earlier Quran
  slice (Latin and Arabic surah names in the UI face), with no Mushaf page glyphs. So I don't
  read them as QUL rasters. **Recommendation:** confirm they came from a Tanzil build. If not,
  swap them for the Hadith or Adhkar shots until O5 regenerates everything.

### New strings to review (ar)

| Key | en | ar |
|---|---|---|
| `onboarding_close` | Close | إغلاق |
| `onboarding_page_of` | Page %1$@ of %2$@ | الصفحة %1$@ من %2$@ |
| `onboarding_phase_settings` | Settings | الإعدادات |
| `onboarding_phase_permissions` | Permissions | الأذونات |
| `onboarding_phase_features` | Features | المزايا |
| `onboarding_phase_rail_label` | %1$@, part %2$@ of %3$@ | %1$@، الجزء %2$@ من %3$@ |

### How the previews were checked

A throwaway test (deleted, never committed) hosted every preview variant in a window on the
simulator, run once with `-testLanguage en` and once with `ar`, and wrote 64 PNGs. Looked at
iPhone, iPad landscape and portrait, Mac and Slide Over, in both languages and both appearances.
Arabic mirrors the top bar, the rail order and fill, the dots and Back/Continue; glass renders on
the 26 runtime. In the Xcode canvas the copy follows the canvas locale (Canvas Device Settings),
as `LocalizationManager` reads the main bundle.

### Manual checklist (O1)

- **iPhone:** swipe in Arabic. Swiping right→left should go *back*. If it goes forward,
  `DragGesture.translation` mirrors too: drop the RTL flip in `OnboardingFlow+Platform.swift`.
  Also check the selection haptic on page change.
- **iPad:** hardware-keyboard ← / → in English and Arabic; Slide Over shows the phone layout with
  the iPad mockup; Stage Manager resize crosses the size-class boundary without losing the page.
- **Mac:** ← / → page; Return = Continue; the MacBook zoom stays inside the card.
- **All:** the iOS 17 / macOS 15 fallback (bordered buttons) is untested on an old runtime; there's
  no iOS 17 simulator here.

---

## O2 — camera

| Task | Commit | What |
|---|---|---|
| O2.1 | `c9787d0` | `UnitRect`, `UnitPosition`, `OnboardingFocus` (`.none` / `.rect(padding:spotlight:)` / `.corner(scale:)` / `.stops`), `OnboardingCameraShot`, `OnboardingCameraMath` (fit + clamp). Pure Domain. |
| O2.2 | `9bf263a` | 22 math/shot tests: identity, never zoom out, each corner and its fixed point, `maxScale`, tighter axis, padding, clamp at all four edges, unmirrored coordinates, degenerate sizes, stop flattening. |
| O2.3 | `b3379bf` | `onboardingCamera` + `onboardingSpotlight`; flow steps the camera path; `OnboardingZoom` removed; render test (red/blue image framed in LTR and RTL). |
| O2.4 | `1c2fed4` | DEBUG `OnboardingLaunchOptions` + `OnboardingFocusEditor`, hooked in `RootView` under `#if DEBUG`; parsing tests. |

### Decided

1. **Corners and rects are one thing.** `.corner(p, scale: s)` flattens to the rect that scaling by
   `s` about `p` leaves on screen, so there is one transform, one clamp and one set of tests.
2. **Screenshot coordinates are absolute (left/right), never leading/trailing.** `UnitPosition` has
   `topLeft`/`topRight`, not `.topTrailing`. A screenshot is a picture, and an Arabic capture already
   has its content on the right. The plan's Mac example `.corner(.topTrailing)` becomes
   `.corner(.topRight)` (the menu bar's right side isn't mirrored by macOS in Arabic either).
3. **The camera pins left-to-right around its own transform and restores the reading direction
   inside.** Without the pin an Arabic screen gets framed on the mirror image of every rect. The
   render test fails without it (checked by removing the pin for one run). Restoring the direction
   inside matters for O4's live screens, which must still lay out in Arabic.
4. **Stops run on a task in `OnboardingFlow`, not a `keyframeAnimator`** (the prompt said keyframes).
   The camera (on the device) and the spotlight (on the screenshot inside it) are two modifiers on
   two views. One stop index in the flow keeps them on the same shot, each step is an ordinary
   animated change, and the last stop stays put when the path ends. Restarts per page via
   `.task(id:)`; under Reduce Motion the path never runs and every page is the whole screen.
5. **`maxZoomScale = 3`** in `OnboardingConfiguration`; beyond that a screenshot's pixels run out.
6. **The editor moves the screenshot inside the screen on every device**, where the iPhone/Mac
   layouts move the whole device. With the clamp both frame the same rect; only the bezel differs.
   Copy writes `.rect(UnitRect(x: 0.050, …))`, omitting default arguments.

### Seen

- Snapshots (throwaway test, deleted): phone Permissions page in Arabic, stop 1 (spotlight + ring
  on the next-prayer card, in absolute coordinates) and stop 2 (`.corner(.bottom, 1.4)`); iPad
  Quran `.corner(.topRight, 1.3)` pushing the sidebar out; Mac Quran; Reduce Motion (no path).
- Editor on the iPhone 18 Pro simulator and as a Mac app (process in Arabic): screenshot in the
  right mockup, controls left-to-right.
- A detour worth not repeating: `xcodebuild test` takes minutes to build and launch even for a
  0.01 s test, which I first misread as a hang in the camera path. The test itself ran in 12 s.

### Open / for the device

- **Whole-device zoom overflows the layout's top edge.** At `.corner(.bottom, …)` the phone rises
  under the Skip/Back buttons (glass, so still legible). The kit had the same overflow.
  **Recommendation:** decide in O7 while tuning real targets. Either clip the device to the safe
  area under the top bar, or keep phone targets in the top two-thirds.
- **Editor interaction not exercised by me:** drag a rect, Play, Copy, and paste the literal into
  Xcode, on iPhone and Mac. Launch arguments: `-onboardingFocusEditor Preview/phone-home
  -onboardingDevice phone` (Mac: `Preview/mac-home`, `mac`).

---

## O3 — domain, catalog and flow

| Task | Commit | What |
|---|---|---|
| O3.1 | `cc16a1c` | `OnboardingPage`, `OnboardingPlatform(s)`, `OnboardingPageKind` + `OnboardingFeature`, `OnboardingCatalog` (`pages(for:seenVersion:)`, `routeDecision`), `OfflineCity`; 28 strings. |
| O3.2 | `fe97d06` | `OnboardingDraft` (optional fields + `touched`); `OnboardingState` carries draft + page id; `config`/`coordinates` become views over the draft. |
| O3.3 | `4a414d7` | `onboardingSeenVersion` / `onboardingResumePage` keys; repository version + legacy migration + resume; use case writes only touched fields through `OnboardingPreferenceWriting`, version last. |
| O3.4 | `2784da8` | `AppRouter(onboarding:)`; `NoorOnboardingCatalog`; view model pages/index/resume/jump/cities/login item/`finishFlow`; coordinator `finish`/`jump`/`prepareToResume`; `OnboardingPreferenceWriter`. |
| O3.5 | `22f8de5` | Accessory slot on layouts; `Steps/OnboardingStepPanel`; `OnboardingView` routed from `RootView`; DEBUG `-onboardingReset`; UI tests. |
| O3.6 | `517f4a7` | 32 unit tests (catalog, cities, draft, completion through spy and real managers, version/migration/resume, paged flow). |

Unit suite: 1,334 tests green. UI tests `OnboardingFlowUITests` (skip → Home, walk every page → Home)
pass on **iPhone 18 Pro** and **iPad Pro 13-inch (M4)** simulators. Mac: see below.

### Decided

1. **Method and madhab are still written on every completion** (`rules-checker` flagged it). This
   follows plan §3.4 ("as today"), and it's load-bearing: with the key unset the app falls back to
   Muslim World League, not the region's method, so an Egyptian reader who never touched the picker
   would silently lose the Egyptian method. The page shows the preselection, and continuing past it
   is the answer. **For Saad:** if you'd rather store the region's method only when the reader
   touched the picker, `CalculationSettings` would have to compute the regional default instead.
   That's a change outside onboarding.
2. **A What's New run writes no seed**, only touched choices and the version. Otherwise its
   untouched `state.config` (the regional default) would overwrite the reader's stored method.
   `completeOnboarding(with: OnboardingSeed?, version:)`.
3. **`.calculationMethod` is its own page kind for now** (the plan's kinds fold it into Location in
   O6). That keeps today's flow intact through the re-host.
4. **City preselection applies on denial.** In EG or SA, when the device gives no position, the
   obvious city is *selected and shown with a check* (changeable, *Other* → coordinates), the way
   the method shows its preselection. Elsewhere nothing is selected. **For Saad:** the stricter
   alternative is to show it only as a suggestion until tapped, which means no reminders until the
   reader taps.
5. **Skip (top bar) ends the whole run** (the kit's semantics) and reaches Home; unanswered
   permissions are recorded `skipped`, never `denied`. Moving past a permission page without
   answering also records `skipped`, which is what the old per-step Skip did.
6. **Coordinates/method/madhab moved into the draft**; `OnboardingState.config` and `.coordinates`
   are now computed get/set over it with the regional default. The old step machine and all its
   tests run unchanged.
7. **`OnboardingPreferenceWriting`** (Domain protocol, `@MainActor`) with `OnboardingPreferenceWriter`
   (Data) over `ThemeManager`, `LocalizationManager`, `ReminderPreferences`, `AppIconSwitching?` (iOS),
   `LaunchAtLoginServicing?` (Mac). Choices land in their owners, so Home reflects them immediately
   with no relaunch. The icon change is fire-and-forget.
8. **Reminders are stored per prayer moved** (`[Prayer: Bool]`): turning Fajr off writes only
   `reminderFajr`.
9. **Language/theme/feature/widgets/ready pages are showcase-only until O4/O6/O7/O8** (title + body +
   screenshot, no controls).
10. **`#if os` in `AppContainer`** for iOS icons vs the Mac login item. The checker flagged it; the
    composition root already has eight such blocks and is where this belongs.
11. **DEBUG `-onboardingReset YES`** clears only the flow keys (version, legacy flag, resume) so UI
    tests can do a first run without reinstalling.

### New strings to review (ar)

| Key | ar |
|---|---|
| `onboarding_language_title` / `_body` | اللغة والأرقام / اختر كيف يكتب نور التواريخ والأوقات والأرقام. |
| `onboarding_theme_title` / `_body` | اجعله على ذوقك / اختر المظهر ولون التمييز وأيقونة التطبيق. |
| `onboarding_login_item_title` / `_body` / `_toggle` | الفتح عند تسجيل الدخول / أبقِ الصلاة القادمة في شريط القوائم منذ لحظة تسجيل الدخول. / فتح نور عند تسجيل الدخول |
| `onboarding_mushaf_title` / `_body` | المصحف كما طُبع / اقرأ صفحةً صفحة، وكل كلمة في سطرها المطبوع. |
| `onboarding_quran_title` / `_body` | اقرأ وتدبّر / آيةً آية، مع الترجمة والتفسير تحتها. |
| `onboarding_hadith_title` / `_body` | صحيحا البخاري ومسلم / ابحث في الكتابين واحفظ ما تريد تذكّره. |
| `onboarding_calendar_title` / `_body` | التقويم الهجري / التواريخ الهجرية وقمر الليلة والأيام المهمة. |
| `onboarding_adhkar_title` / `_body` | أذكار لكل وقت / حصن المسلم كاملًا، مع عدّاد يحفظ موضعك. |
| `onboarding_widgets_title` / `_body` | في لمحة / الصلاة القادمة والتاريخ وآية اليوم على شاشتك الرئيسية. |
| `onboarding_ready_title` / `_body` | كل شيء جاهز / يمكنك تغيير كل ما اخترته لاحقًا من الإعدادات. |
| `onboarding_city_title` / `_other` | أو اختر مدينة / مدينة أخرى |
| `city_*` | القاهرة، الإسكندرية، مكة المكرمة، المدينة المنورة، الرياض |

### Manual checklist (O3)

- **iPhone:** fresh install (or `-onboardingReset YES`) → Allow location → grant → check mark; repeat
  with deny → city chips (in an EG/SA region one is pre-checked) → *Other* → type coordinates; the
  method page; notifications allow/deny; Ready → Home shows the chosen city's times.
- **iPad:** same, landscape and portrait; the panel sits under the copy in the side column.
- **Mac:** the login-item page appears only here; the toggle registers after Ready (needs a Release build in
  `/Applications` to actually take effect, per CLAUDE.md).
- Thirteen to fifteen page dots plus the rail is busy on iPhone. Revisit in O7/O8.

---

## O4 — phase ① Settings

| Task | Commit | What |
|---|---|---|
| O4.1–O4.3 | `f0efeb8` | Live mini Home, language & format step, theme & appearance step, ThemeRipple, `screen` slot, AX-size phone layout, `-onboardingPage`. **One commit for three tasks** (they share the view model, root view and panel switch, so separate commits wouldn't build). |
| O4.4 | `665eb24` | 7 unit tests (draft vs preview vs store, nothing-touched writes nothing, picks land in owners' keys, language stores nothing) + `OnboardingResumeUITests`. |

Unit suite 1,341 green; UI: `OnboardingFlowUITests` ×2 and `OnboardingResumeUITests` pass on iPhone 18 Pro.

### Decided

1. **The live preview is the real `HomeHeader` + `NextPrayerCard`**, driven by a `HomeViewModel` built
   in `OnboardingPreviewEnvironment` over an `InMemorySettingsStore` seeded once from the reader's four
   choices (accent, appearance, digits, clock). `refresh()` only: no location, no tips, no ticking.
   Built only when onboarding will show.
2. **No `.themed()` inside the frame.** Its `preferredColorScheme` would repaint the whole window, so
   the mini Home sets `\.theme`, `\.colorScheme`, tint and the localization manager directly. The
   flow's root does use `preferredColorScheme`, so an appearance pick repaints the onboarding at once.
3. **Language cards show endonyms** (`language_arabic_native` / `_english_native`, same text in both
   locales) with the localized name beneath, so a reader finds their language in either UI.
4. **The language-switch sheet appears 0.9 s after the tap**, so the mirrored mini Home is seen
   first. *Open Settings* saves the resume page, then opens the system page. Mac: the System Settings
   path in the text plus the Language & Region URL, as Settings → Language already does.
5. **Ripple = cover, apply, reveal.** The circle is the new ground (bezel near-black for dark,
   `surface` for light) or the new accent at 35%. The choice is applied once the circle covers the
   screen, so the change is never seen half-done.
6. **The icon dock is inside the device frame** (bottom of the mini Home), not a separate row. A
   separate row made the iPhone panel so tall that the device shrank to a sliver.
7. **Phone layout: copy + panel capped at 55% of the height and scrolled past it** (`ViewThatFits`).
   At `AccessibilityL` the device frame had vanished and Continue was clipped. Fixed and checked on
   the simulator.
8. **Sample times in the mini Home come from the device's last known position** (else Makkah) in
   the device's time zone. In the simulator that gave "Fajr 12:43 PM". O5's screenshot mode pins
   Makkah and a fixed clock for captures.

### Manual checklist (O4)

- **iPhone:** language page in ar and en: tap the other card, watch the mini Home mirror, then the
  sheet; *Open Settings* → change language → app relaunches on the language page. Digits and clock
  pickers: times roll. Theme page: each appearance and accent ripples from the tap; the icon hops
  onto the dock; Ready → the icon alert from iOS appears and Home uses the chosen accent.
- **iPad:** same, landscape and portrait; the mini Home is laid out at iPad size.
- **Mac:** language sheet shows the System Settings path; no icon section; the appearance
  pick repaints the window.
- **All:** Reduce Motion: no ripple circle, a cross-fade. VoiceOver: cards and swatches read
  their names and "selected".
- **Mac UI tests are unverified:** `OnboardingFlowUITests` on macOS fails at its first wait (the
  primary button is not found), though launching the Mac app by hand with `-onboardingReset YES`
  shows onboarding correctly (screenshot taken). Worth a look in Xcode. I suspect the Mac runner
  attaching to a stale app instance. Separately, **the Mac card is taller than the default window,
  so its top is clipped.** Mac presentation is O7's (D6).
