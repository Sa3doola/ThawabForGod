# Home redesign: Plan

**Status: FINAL** (2026-12-08). D1–D5 are accepted and D6 is deferred (§6). Every item in `REVIEW.md` is dispositioned in §7, and the accepted ones are already folded into §3–§5. Implementation follows §5 as written.

**Addendum A** (§8, 2026-12-09) adds T17–T19, glass surfaces for the shortcuts, Continue reading and Recent activity. Where it overrides §3–§5, §8.1 says so by number.

Scope: `Features/Home`, plus the Shared tokens it uses and one rule in the split view. The Today screen, the month, the Prayer Settings sheet and the widgets stay as they are, except where this plan says otherwise.

**Fixed inputs**

- **R1 content stays** (`docs/prayer-times/REQUIREMENTS.md`). The hero keeps the Hijri date, the city, the next prayer's name with a live countdown under it, the six times, midnight and the last third under them, and a tap that pushes Today. This plan changes how that content is arranged. It adds nothing to R1 and removes nothing from it.
- The design rules come from the appllama design skill (HIG fidelity, semantic colour, native controls, navigation, motion and anti-slop), written in SwiftUI, together with CLAUDE.md: `Theme` and `.appFont` only, `L10nKey` for every string, `LocalizationManager` for every number, iOS 17 and macOS 15 APIs, and no hand edits to the pbxproj.
- Layout depends on **the width Home actually gets**, never on the device. Size class picks the app shell (tab bar or sidebar). Inside Home, the measured content width picks the tier.

Sources: `current-light-1/2`, `current-dark1/2` (ours, iPhone, Arabic, 8 Dec 2026, 9:28 PM, after Isha) and `OtherAppHome1–6` (references), all in `refs/`. The code read was `Features/Home/**`, `Shared/Theming/**`, `App/MainSplitView.swift`, `App/MainInterfaceView.swift`, `Core/Layout/FoldGeometry.swift` and `ThawabForGodTests/Theming/AppBreakpoint*Tests.swift`.

---

## 1. Problems with the current Home

Severity: **H** is visible on every launch or is wrong, **M** costs clarity, **L** is polish. File references are to the code at `4c6c7b9`.

### 1.1 Hierarchy

| # | Sev | Problem | Evidence |
|---|---|---|---|
| P1 | H | **After Isha the hero's day strip shows nothing.** The countdown is for tomorrow's Fajr, but the strip draws *today's* six times. All six are dimmed to 45 %, and none is picked out, because `isUpcoming` is false whenever `upcoming.isTomorrow` (`NextPrayerState.swift`). The widget already solved this: after Isha its list turns over to tomorrow and marks Fajr. | `current-light-1`: every marker is grey and no tile is drawn. Compare `OtherAppHome1`, where tomorrow's Fajr is a filled tile. |
| P2 | H | **The countdown is not the biggest thing in the hero.** The name is `title2` (22). The time and the countdown are both `headline` (17) and sit side by side, so the number being counted down and the clock time get equal weight. Above them are five stacked lines (Hijri date, city, "Next prayer", the name, "Tomorrow"), so the eye reaches the number last. | `NextPrayerCard.swift:226–273`, `:303–322`. Compare `OtherAppHome4`, where the countdown is the display number and the name and "tomorrow" share one line. |
| P3 | M | **Two titles.** An inline nav title, "الرئيسية" (Home), sits above a `title2` greeting that does the title's job. The tab bar already says "Home". | `HomeView.swift:62–70`, `HomeHeader.swift` |
| P4 | M | **Tappable cards give no sign that they are tappable.** The hero, the Continue reading card and the calendar card are `Button`s with `.plain` style, with no chevron and no press feedback. The reader can't tell that the hero opens Today. | `.buttonStyle(.plain)` in three files. The design skill's motion laws call for press-in feedback on cards. |
| P5 | L | **The blurred "sun" in the corner reads as a smudge**, and at Isha it is a sun at night. It is decoration that doesn't depend on the prayer. In RTL it lands at the top left, beside nothing. | `DayRampBackground.swift` (`sun`). The skill's anti-slop law 1 bans this kind of glow. |
| P6 | L | Dead code says the rail is "the card's own bottom edge", but the overlay that did that is commented out and the rail is inline. The comment and the code disagree. | `NextPrayerCard.swift:80–84` |

### 1.2 Density and repetition

| # | Sev | Problem | Evidence |
|---|---|---|---|
| P7 | H | **One fact is shown two or three times on one screen.** The Hijri date appears in the hero and again, large and in accent, in the calendar card. The Gregorian date appears in the header and in the calendar card. "Al-Fatiha, verse 1" appears in Continue reading and again as the first Recent activity chip. The calendar has three ways in: its card, its shortcut and its circle. | `current-light-1/2`. T9's review fixed only the header's half of this. |
| P8 | M | **The shortcuts grid leaves an orphan and its circles don't line up.** An adaptive grid at `76` puts four circles in the first row and one in the second. The two-line label "أسماء الله الحسنى" makes its cell taller, and centre alignment pushes that circle above its neighbours. | `current-light-2`; `ShortcutsSection.swift:30–33`, with no `alignment: .top` on the cells |
| P9 | M | **Recent activity is cut off flat at the page margin**, not at the screen edge. The horizontal scroller is inside the padded stack, so the next chip is cut by an invisible wall 24 pt in from the edge. On iPad and Mac, two or three chips sit in a scroller that has nothing to scroll. | `current-light-2`, bottom left; `RecentActivitySection.swift:27–40` |
| P10 | M | **A new moon is drawn as a black hole.** At 0 % illumination `MoonView` draws a black disc on a dark tile. | `current-light-1/2` |
| P11 | L | Margins are 24 pt on every side at every width. On a 375 pt phone that takes width from the six-column strip, which is exactly what the comments in `DayPrayerRow` and `NextPrayerCard` complain about. Phones conventionally use 16. | `HomeView.swift:58` |

### 1.3 Consistency

| # | Sev | Problem | Evidence |
|---|---|---|---|
| P12 | M | **Accent is spent on content.** The calendar card's Hijri date is drawn in the accent colour, the same green as "Customize" and the active tab. Accent should mean action, active or progress. | `IslamicCalendarSection.swift:49` |
| P13 | M | **Card chrome is put together by hand in each file.** `.padding()` (16) is used in some places and `AppSpacing.md` in others. The moon tile uses literals: radius `12`, padding `6`, frame `52`. The book icon uses a literal `32`. The header uses spacings `8` and `4`, and `StatusNotice` uses `12` and `48`. Light-mode cards get **both** a hairline and a shadow, and dark-mode cards get only the hairline. | `grep` in §1 of the task list; `AppCard.swift`, `AppElevation.swift` |
| P14 | M | **"Customize" sits in the wrong place.** It customizes the whole of Home but appears as a link in the *shortcuts* header. Hide the shortcuts section and the only way into the editor goes with it, apart from the editor itself. | `ShortcutsSection.swift:45–57` |
| P15 | L | The toolbar is commented out in `HomeCoordinatorView`, but CLAUDE.md still describes a Qibla button and a Library menu in Home's toolbar. The docs have drifted from the code. | `HomeCoordinatorView.swift:42`, CLAUDE.md "Navigation" |
| P16 | L | **Loading and unavailable states are plain text.** Loading is a spinner, not a placeholder in the hero's shape. Unavailable says what's wrong and offers no way to fix it. The city arrives late (reverse geocode), adds a line, and pushes everything below it down. | `HomeView.swift:268–281`, `NextPrayerCard.swift:236–244` |

### 1.4 RTL

| # | Sev | Problem | Evidence |
|---|---|---|---|
| P17 | M | Recent activity is clipped on the **leading** side in LTR and the **trailing** side in RTL. See P9. In Arabic that is the side where the row continues. | `current-light-2` |
| P18 | L | `activity_progress` is `⁦%1$@ / %2$@⁩` in both languages. The isolate keeps the digits in order, but an Arabic reader reads "١٠ / ٣٤" as a fraction, not as "10 of 34". The reference apps write "١ من ٧٥". | `Localizable.xcstrings`; `OtherAppHome5` |
| P19 | L | `place` strings are joined with an em dash and string interpolation (`"\(name) — \(verse)"`). This works today because each piece is already localized, but a format key is the project's rule for numbers inside sentences. | `ContinueReadingSection.swift:52`, `RecentActivitySection.swift:95–110` |
| P20 | L | The previews pin Arabic by setting `\.layoutDirection` and `\.locale` by hand, and only the hero has an Arabic preview. The other sections have no RTL preview, and none has a preview at any width other than the canvas default. | all `#Preview`s under `Features/Home` |

What already works and must survive: the ramp as the time of day, the single card holding the countdown and its strip, the 3×2 strip at accessibility sizes, equal-width grid columns, the countdown read aloud as a sentence, isolates around countdowns, a user-arranged section list, and pairs that never reorder the user's arrangement.

---

## 2. Patterns worth taking from each reference

Patterns, not pixels. Each row ends with what **not** to take.

| Ref | Take | Leave |
|---|---|---|
| **1**: dark green and gold, Arabic, "طابت ليلتك" | The greeting is the screen's one large title, with the weekday and date under it. The hero starts with an eyebrow ("الصلاة القادمة"), puts the name at display size with the time beside it, and then the progress bar. **The next prayer gets a solid filled tile** in the strip, not an outline. Night times are **small chips** in one row under the strip. The **Hijri date, moon and next occasion share one banner** ("الإسراء والمعراج بعد ٢٨ يوم") instead of repeating the date. A forward chevron on the tappable banner. Shortcuts sit in a container. | Its gold, green, blue and purple tiles: four hues breaks "one accent". The promo cards ("صلاة الأسرة"). The location dropdown pill at the top (Noor's location lives in Prayer Settings). |
| **2**: navy, English, ring timer | The difference between **the prayer whose window is open** ("Now: Isha") and the next one. Noor already has `currentPrayer`, so the strip can show *current* quietly and *next* strongly. | The circular ring next to a second copy of the time. The 12 illustrated icons in three drawing styles. The prayer tracker (removed in prayer-times T1, deliberately). The "Sahih" badge, which Noor does not make that claim about. |
| **3**: Ameen, light green | **Teach customization with a tip** ("Touch and hold to arrange your Home") instead of a permanent link; Noor has TipKit. At wide widths, **Hijri and Gregorian side by side as two columns** of one date block. A **section header with the location trailing**. At wide widths, prayer times as tiles where the next one is larger: useful in the wide hero. | The wordmark as a title, the ad banner, the "Did you pray on time?" tracker, the outlined round toolbar buttons. |
| **4**: dark green, "تصبح على خير" | **The countdown is the display number**, with "الوقت المتبقي" as its caption. **The name and "tomorrow" share one line** ("الفجر غداً"), so the hero loses a row. A plain times row with no icons, as the densest option when space is short. The trailing toolbar has a few icons and no text. | Four coloured shortcut circles (four hues). The "learn today" stats card at 0 %, an empty state presented as content. |
| **5**: "أدوات المسلم", feature cards | **Two-column cards that each carry a live fact**: the calendar card says "رمضان بعد ٦٢ يوم", the names card says "99", the tasbih card shows progress dots. That is what makes a half-width card worth its space at medium and wide widths. "١ من ٧٥" as the progress format. | A different hue per icon tile. A screen of tools with no hierarchy. |
| **6**: same app, "today's worship" | A **compact prayer card**: name and time on one side, the countdown in accent on the other, and a times row where **next** is tinted and **current** is neutral (two highlight states). **Action-led cards for the time of day** ("اقرأ أذكار المساء"). | The online Qibla map, which breaks offline-first. A gradient and glow on every card. |

**Deferred, and the owner decides:** a time-aware "Now" card (morning adhkar after Fajr, evening adhkar after Asr, sleep adhkar after Isha) appears in refs 1 and 6 and would be cheap, because the adhkar chapters already have slugs. It is a new section, not a redesign of an existing one, so it is the optional task **T14** below and is not in the layouts.

---

## 3. New Home layout

### 3.1 Width classes

There is one decision point and one input. `HomeView` measures **its own width**, which is the detail column on iPad and Mac and the screen on iPhone. A pure function maps that width to a class:

```swift
nonisolated enum HomeWidthClass: Sendable { case compact, medium, wide }

AppBreakpoint.homeWidthClass(width:isAccessibilitySize:) -> HomeWidthClass
//  width <  480 (cardsPair, existing)  → .compact
//  480 ≤ width < 860 (homeWide, new)   → .medium
//  width ≥ 860                          → .wide
//  isAccessibilitySize                  → .compact at any width (as today)
```

Size class still chooses the shell (`MainInterfaceView`: tab bar or sidebar). Home never reads it, because a half-width iPad and a phone have the same size class and different widths. There are no `UIDevice`, `userInterfaceIdiom`, orientation or screen-bounds checks.

**Where each context lands**, using the width Home gets. Sidebar ideal is 220 (`MainSplitView`). The Duo sizes are the derived figures from `AppBreakpointDuoTests`.

| Context | Window | Shell | Home width | Class |
|---|---|---|---|---|
| iPhone portrait | 375–440 | tab bar | 375–440 | compact |
| iPhone Duo **folded** (cover) | 466 | tab bar | 466 | compact (14 pt under 480, already pinned) |
| iPad Slide Over, ⅓ split, ½ split in portrait | 320–~410 | tab bar | same | compact |
| iPhone landscape (compact width class) | ~667–956 minus safe areas | tab bar | ~620–832 | medium |
| iPhone Duo **unfolded**, 626-wide reading | 626 | sidebar | **406 → compact** ⚠, or **626 → medium** with D2 | medium (needs D2) |
| iPhone Duo unfolded, 890-wide reading | 890 | sidebar | 670 | medium |
| iPad ½ split landscape (11″ / 13″) | ~590 / ~683 | tab bar | same | medium |
| iPad portrait, full screen | 744–1024 | sidebar | 524–804 | medium |
| Mac at minimum window | 720 | sidebar | 500 | medium |
| Mac at default window | 1100 | sidebar | 880 | wide |
| iPad landscape, full screen | 1133–1366 | sidebar | 913–1146 | wide |

Why 860, and why it is pinned: the Mac's default window is 1100 − 220 = 880, so it must be wide. The largest iPhone in landscape is about 832 and should stay medium. iPad mini in landscape is 913. Each of those margins goes into a test, in the style of `AppBreakpointDuoTests`, so that moving the threshold fails with the message "iPad mini moved tier". A Mac sidebar dragged to its 320 maximum moves the Mac default to 780 and medium. That is correct, because the rule is about width.

**D2: the sidebar's default visibility (shell change, flagged).** With the sidebar shown, the unfolded Duo in its 626-wide reading gives Home 406 pt, which is a phone. That does not meet the brief's "Duo unfolded = medium". The rule: **when the window is narrower than sidebar ideal + `cardsPair` (220 + 480 = 700), `MainSplitView` starts with `columnVisibility = .detailOnly`**, and the system's sidebar button stays in the toolbar. The default is reapplied only when the window **crosses** 700, so a user who opens or closes the sidebar keeps that choice until the window crosses the line again. The iPad mini in portrait (744) and the Mac at its minimum (720) are both above 700, so they keep the sidebar.

**What is measured where (review item 4).** There are two measurements, and neither depends on the other.

- **T2 measures the window.** A `GeometryReader` (or `onGeometryChange`) goes *outside* the `NavigationSplitView` in `MainSplitView`, above `.id(selectedTab)`. Its width is the scene's width on iPad and the Duo and the window's content width on the Mac. That is the only input to the 700 pt default.
- **Home measures itself** (§3.7 rule 1). Its class comes from the detail column's real width, so a sidebar the user drags anywhere from 180 to 320 pt lands Home in the right class with no estimate involved.

The 220 pt in the table above is only for predicting which tier a device lands in. Tests pin the class at sidebar widths 180, 220 and 320 for the Duo (626 and 890), the iPad mini and the Mac default.

### 3.2 Page skeleton (all classes)

```
NavigationStack (Home's own, unchanged)
└ ScrollView  ← root, contentMargins per class
   ├ Date line + today's events      (the greeting is the nav title; see 3.6)
   ├ Hero (pinned, always full width)
   └ HomeFlowLayout(class)           ← the user's sections, in their order
        span(.full | .half) per section
```

`HomeFlowLayout` is a custom `Layout`, which replaces today's three branches (`LazyVStack`, `pairedRows`, `board`). It places its children **in source order**, so VoiceOver order always matches single-column order. Today the board reads column 1 and then column 2, which is 1, 3, 5, 2, 4. It is switched with `AnyLayout` so a card keeps its identity when the class changes. It is not lazy, which is fine at fewer than eight sections.

| Class | Page margin | Card gap | Max content width | Flow |
|---|---|---|---|---|
| compact | 16 (`lg`) | 16 (`lg`) | none | one column, every section full |
| medium | 24 (`xl`) | 16 (`lg`) | none | one column; **adjacent** `.half` sections pair (the rule today: never reorder) |
| wide | 32 (`xxl`) | 24 (`xl`) | 1100 (`fourColumn`), centred | two columns, dealt by index (stable, as today); everything below the hero is `.half` |

Spans (`HomeSectionKind.span(in:)` replaces `canPair`):

| Section | compact | medium | wide |
|---|---|---|---|
| nextPrayer (hero) | full | full | full |
| shortcuts | full | full | half |
| continueReading | full | **half** | half |
| islamicCalendar (Moon and occasions) | full | **half** | half |
| lastActivity | full | full | half |
| ayah/hadith/dua of day (reserved) | full | full | full (a passage at half width is two words a line) |

**D3: default order.** Continue reading and the calendar card only pair when they are adjacent, and in today's declaration order Recent activity sits between them. Move `islamicCalendar` above `lastActivity` in `HomeSectionKind`. This changes only users who have never customized, because their layout is derived from the declaration order. Anyone with a stored arrangement keeps it.

### 3.3 Compact (iPhone, Duo folded, narrow Split View)

```
┌ Good evening ─────────────────── [⚙︎] ┐  large nav title · Customize button
│ Tuesday 8 December 2026                │  callout, secondary
│ [ Event badge, only on an event day ]  │
│┌──────────────────────────────────────┐│  HERO (ramp)
││ ⌖ Desouk        28 Jumada II 1448  › ││  meta row, one line (no jump when the city arrives)
││ ◌ NEXT PRAYER · TOMORROW             ││  eyebrow; "tomorrow" merged in (ref 4)
││ Fajr                       5:11 AM   ││  title bold ⟷ title3 secondary, baseline-aligned
││ 7:42:23                              ││  DISPLAY, tabular, numericText
││ ▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬░░░░░░░░░░           ││  rail
││ ┏━━━━┓                               ││
││ ┃Fajr┃ Sunr. Dhuhr Asr  Magh. Isha   ││  six columns; next = FILLED tile; current = tint
││ ┃5:10┃ 6:43  11:50 2:36 4:55  6:19   ││  after Isha: tomorrow's six (P1)
││ ┗━━━━┛                               ││
││ (☾ Midnight 11:03 PM)(✧ Last third 1:06 AM) ││  two chips; stacked at AX sizes
│└──────────────────────────────────────┘│
│ Shortcuts                              │  section header (no link: P14)
│  ◯     ◯     ◯     ◯     ◯             │  one row, n ≤ 5 equal columns, top-aligned
│ Adhkar Tasbih Qibla Names …            │  labels reserve two lines
│┌ 📖 Continue reading                  ›┐│
││    Al-Fatiha · verse 1               ││
│└──────────────────────────────────────┘│
│┌ Moon and occasions                  ›┐│
││ Isra' and Mi'raj in 28 days    (moon)││  occasion leads; no repeated dates
││ New moon · 0 %                       ││
│└──────────────────────────────────────┘│
│ Recent activity                        │
│ [Tasbih  Allahu akbar  10 of 34][Adh…  │→ bleeds to the screen edge (P9)
└────────────────────────────────────────┘
```

In RTL the whole page mirrors and nothing is special-cased. The meta row's city is on the right and the Hijri date on the left. The strip runs Fajr to Isha from right to left. The chevrons are `chevron.forward`. The rail fills from the leading edge.

### 3.4 Medium (Duo unfolded, iPad portrait, narrow Mac window)

```
┌ Good evening ────────────────────────────────────────────── [⚙︎] ┐
│ Tuesday 8 December 2026                                           │
│┌─────────────────────────────────────────────────────────────────┐│
││ HERO: the compact arrangement, inner padding 24; the strip's     ││
││ six columns get room for the symbol, name and time at full size  ││
│└─────────────────────────────────────────────────────────────────┘│
│ Shortcuts                                                         │
│   ◯        ◯        ◯        ◯        ◯        (up to 6 per row)   │
│┌ Continue reading         ›┐ ┌ Moon and occasions             ›┐ │  .half + .half
││ Al-Fatiha · verse 1       │ │ Isra' and Mi'raj in 28 days (☾) │ │  top-aligned,
│└───────────────────────────┘ └─────────────────────────────────┘ │  equal height
│ Recent activity                                                   │
│ [ card ]  [ card ]  [ card ]          ← equal grid if it fits,     │
│                                         else the edge scroller    │
└───────────────────────────────────────────────────────────────────┘
```

On the unfolded Duo (with D2) the gutter between a pair **sits over the hinge** when a vertical division is active. `FoldGeometry` becomes its second caller (see T5). The hero spans the fold and is not displaced, following Apple's guidance that scrolling card content runs across a fold. A horizontal (tabletop) fold through the scroll view displaces nothing.

Coordinates: T5 calls `FoldGeometry.resolveDivision(in:)` with **Home's own** `GeometryProxy`, the one that measures the flow layout, not the window's. Reserved regions come back in that proxy's local, layout-direction-mirrored space, which is how the Mushaf pager already uses it. So the hinge is measured from Home's leading edge with no conversion. Two cases get no gutter, and the pair splits evenly: a division that falls outside Home's width (the sidebar is showing and the hinge runs through it), and a division whose position would leave either column narrower than half of `cardsPair`. Tested at 626 and 890 pt, with the sidebar shown and hidden, in LTR and RTL, through the DEBUG `foldOverride`.

### 3.5 Wide (iPad landscape, Mac)

```
┌ Good evening ──────────────────────────────────────────────────────────────── [⚙︎] ┐
│ Tuesday 8 December 2026                                                           │
│┌─────────────────────────────────────────────────────────────────────────────────┐│
││ ⌖ Desouk · 28 Jumada II 1448                                                 ›  ││
││ ◌ NEXT PRAYER · TOMORROW          │ ┏━━━━━━━┓                                    ││
││ Fajr                  5:11 AM     │ ┃ Fajr  ┃  Sunrise    Dhuhr                  ││  HERO "split":
││ 7:42:23                           │ ┃ 5:10  ┃  6:43       11:50                  ││  zone A | zone B
││ ▬▬▬▬▬▬▬▬▬▬▬▬▬▬░░░░░░░              │ ┗━━━━━━━┛  Asr        Maghrib    Isha        ││  six markers 3×2
││                                   │   (☾ Midnight 11:03 PM) (✧ Last third 1:06 AM)││  night chips under them
│└─────────────────────────────────────────────────────────────────────────────────┘│
│┌ Shortcuts ─────────────────────────┐ ┌ Moon and occasions ────────────────────┐ │
││ ◯   ◯   ◯   ◯   ◯                  │ │ Isra' and Mi'raj in 28 days       (☾)  │ │  two columns,
│└────────────────────────────────────┘ │ New moon · 0 %                       › │ │  dealt by index
│┌ Continue reading                  ›┐ └────────────────────────────────────────┘ │
││ Al-Fatiha · verse 1                │ ┌ Recent activity ───────────────────────┐ │
│└────────────────────────────────────┘ │ Tasbih · Allahu akbar · 10 of 34     › │ │  a vertical list
│                                       │ Adhkar · Morning and evening · 3 of 24 › │ │  at half width
│                                       └────────────────────────────────────────┘ │
└──────────────────────── content capped at 1100, centred ──────────────────────────┘
```

The hero has two arrangements, **stacked** (compact and medium) and **split** (wide). Both keep R1's reading order: headline, then countdown, then the six times, then the night. In the split arrangement zone A reads first, and the night chips stay under the times. Zone B's 3×2 grid is the same arrangement the strip already uses at accessibility sizes, so it is not a new idea. At wide widths six columns would each be about 160 pt, too sparse to read as a timeline.

### 3.6 Header and navigation

- **The greeting becomes the navigation title.** On iOS it uses `.large` display mode, so it collapses on scroll as the system intends. On the Mac it is the window title, with the Gregorian date as `navigationSubtitle` (macOS 11+). On iOS the date line and the event badges are the first row of content. `navigationSubtitle` on iOS 26 is an `#available` upgrade, not a requirement. This removes the second title (P3).
- **Back-button label:** a screen pushed from Home must not show "Good evening" as its back title. The acceptance in T7 pins this. The implementer checks the iOS 17 and 26 behaviour and uses `toolbarRole`, or the pushed screens' own handling, to get a chevron only or "Home".
- **Customize** moves to a trailing toolbar button (`slider.horizontal.3`, labelled "Customize Home"), with a TipKit tip on first run (ref 3). A shortcut circle's context menu also offers "Customize Home". The commented-out Qibla and Library toolbar is deleted, and CLAUDE.md's navigation paragraph is updated (P15).
- **Tips (review item 3).** All three of Home's tips are settled in this plan.
  - **`HomeCustomizeTip` (new).** Its `id` is the fixed string `"home_customize"`, so a rename can't re-show it. Its rule is `HomeTipEvents.opened` donated at least twice. TipKit shows it once: dismissing it or opening Customize invalidates it (`.actionPerformed`).
  - **`HomeTomorrowsPrayerTip` is retired by T6.** Its copy explains the grey strip "not the one already listed for today", and after P1 that strip no longer exists. The type, its `@Parameter`, the reporter method and its two strings are deleted. Its id is never reused.
  - **`HomeHijriDateTip` stays.** Its copy (Umm al-Qura, a sighting can differ by a day) is still true. T6 re-anchors it on the Hijri date in the new meta row.
- Pushes and routes are unchanged. The hero pushes Today (R1), the cards call `open(AppRoute)`, and Customize pushes onto Home's stack. Nothing becomes modal.

### 3.7 Live resize

All of these are the same event, a new width, and need no special code:

- **Duo fold and unfold:** the cover is 466 and compact; inside is medium (D2). `MainInterfaceView` swaps tab bar and sidebar, every path lives on its coordinator (already the case), and Home recomputes its class.
- **iPad Split View and Slide Over:** the size class changes the shell, and the width changes the tier.
- **Dragging a Mac window between 720 and the full screen:** the class changes at 480 and 860 of *detail* width.

Rules that make it hold:

1. **One measurement.** `HomeView` reads its width with `onGeometryChange(for: CGFloat.self)` (back-deployed to iOS 16 and macOS 13), keeps it in `@State`, and derives the class. Nothing caches a width in the view model, the app or a static.
2. **No animation on a class change.** Resizing is continuous and user-driven, so per the skill's frequency gate the platform default applies: the layout snaps. No `withAnimation` goes around the class.
3. **Identity survives.** `AnyLayout` switches the flow, and `section(for:)` keeps the `@ViewBuilder` switch, so cards are reused, not rebuilt. The countdown's `contentTransition` doesn't flash on a resize.
4. **The reader's place survives.** The scroll targets are the direct children of `HomeFlowLayout`:
   - the date row, ID `"header"`;
   - the hero, ID `HomeSectionKind.nextPrayer`;
   - each section, ID its `HomeSectionKind`.

   `.scrollTargetLayout()` goes on the `HomeFlowLayout` container, and `.scrollPosition(id:anchor: .top)` binds a `@State HomeScrollAnchor?` in `HomeView`.

   If the anchored section disappears (Continue reading or Recent activity becomes empty, or the user hides it), the anchor moves to **the next renderable section in the user's order**. If there is none, it moves to the previous one, and as a last resort to the hero. That function is pure and tested in `HomeFlowPlanTests`.

   If `.scrollTargetLayout()` turns out not to register a custom `Layout`'s children on iOS 17, the fallback is a `ScrollViewReader` that calls `scrollTo(anchor, anchor: .top)` from `onChange(of: widthClass)`, with the anchor tracked by `onScrollTargetVisibilityChange` where available and otherwise by the last tap or appearance. T5 records which one shipped.

   UI test (T13): rotate an iPad simulator with Recent activity scrolled to the top, and Recent activity is still the first visible section.
5. **The ticking is not tied to layout.** `HomeViewModel.start()` runs from `.task` on `HomeView`, whose identity does not change with the class, so a resize never restarts the loop or resets the countdown.

### 3.8 States (every class)

| State | Today | New |
|---|---|---|
| Loading | spinner and text | **a hero-shaped placeholder** (ramp for the current prayer, `redacted(reason: .placeholder)` on the words). The computation is local, so this shows for a frame or two at most, but it must not change the height. |
| City not resolved yet | the line appears later and pushes everything down | the meta row is always one line. The Hijri date fills it, and the city slots in without changing the height. |
| City cannot be named (offline, automatic location, never geocoded) | label absent | **"Current location"** (`homeLocationFallback`), with `location.fill`. The meta row never sits empty. This is an **existing R1 limitation**, recorded here and not hidden: a city name needs a geocode, which needs the network, and a manual pick always has its name. |
| Unavailable (no computable day) | grey sentence | the sentence, then a second line saying that changing location or method **may** help, because at high latitudes some days have no computable time (`prayerTimesUnavailableHint`). Below it, a **"Prayer settings"** button opens the existing sheet (`coordinator.isShowingPrayerSettings`). The copy never promises a fix, and T11 tests only that the sheet opens. |
| No night (polar) | night row hidden | unchanged (R1, T9) |
| After Isha | today's strip, all dimmed | **tomorrow's six**, Fajr filled (P1), matching the widget's rule. Exact rule, all on the **place's** clock (T17), never the device's: from Isha+1 s until place-local midnight the strip shows the next civil day's six, and the night chips stay on **tonight** (`state.schedule.night`, unchanged). At place-local midnight `tick()` already rolls the schedule, so the strip *is* the new day, and the night chips keep the previous night until Fajr (T9 rule). There is no visible change at midnight. If tomorrow's schedule can't be computed (polar), the strip keeps today's six with nothing filled, which is today's behaviour, and the countdown still runs. Tested with a manual Cairo place on a London clock at Isha+1 s, 23:59, 00:00 and 02:00 place time, and with tomorrow uncomputable. |
| Between midnight and Fajr | previous night's divisions (T9 fix) | unchanged |
| Place time ≠ device time | caption under the name | the caption moves into the meta row as a second line, `clock` symbol, "Cairo time". At accessibility sizes the meta row wraps (no line limit): city, Hijri date and caption are each a full line, never truncated into one misleading line. |
| Long city names and occasions | wrap | meta row: one line, tail truncation. Occasion line: two lines. |
| Accessibility sizes | 3×2 strip, one column | **One override at every width, iPad and Mac included.** At `isAccessibilitySize` the class is `.compact` (T1), so everything keyed on the class follows from that one fact:<br>• the hero is **stacked**, never split;<br>• the strip is **3×2**;<br>• the night chips **stack**;<br>• the meta row **wraps**;<br>• the flow is **one column**, capped at `contentMeasure` (560) and centred;<br>• shortcuts are a **list of rows** (icon and label, the label wrapping freely, row ≥ 44 pt on iOS and 28 on the Mac).<br>Verified at AX3 and **AX5**, with the long Arabic labels ("أسماء الله الحسنى", "أذكار الصباح والمساء") and VoiceOver order. |

---

## 4. Tokens and components

### 4.1 Colour (no new hues)

| Change | Why |
|---|---|
| **Accent means action, active or progress.** Remove `theme.accent` from the calendar card's Hijri date (P12); it becomes `textPrimary`. Allowed uses after the change: the toolbar button tint, shortcut glyphs, progress bars, the active tile, links. | The skill's anti-slop law 2 |
| **New: `DayRamp.Ink.onRail`**, the dark ink for text on the next-prayer **filled** tile. That tile is `onDayRamp.accent` (the cream `railFill`), so it needs an ink that holds contrast on cream at every ramp stop. | refs 1 and 6. The outline-only tile is too quiet on Maghrib's amber, which the code comment already notes. |
| **Current prayer** in the strip gets `onDayRamp.surface` (ink at 14 %) and no ring. There are two highlight states, **next** (filled) and **current** (tinted). | ref 6 |
| No `fill` or second grey. Icon circles keep `accent.opacity(0.10)`; night chips use `onDayRamp.surface`. | One grey family (warm) |

### 4.2 Type

| Role | Style | Notes |
|---|---|---|
| Screen title | system large title (the greeting) | owned by the navigator, not `.appFont` |
| **Display** (the countdown only) | **new `AppTextStyle.display`**: 40 nominal, Dynamic Type relative to `.largeTitle`, tabular digits, `numericText` | The one display size on the screen. Wide may use 48 through the same style with a `@ScaledMetric` multiplier, never `.font(.system(size:))`. |
| Hero prayer name | `title`, bold | was `title2` |
| Hero clock time | `title3`, semibold, secondary | baseline-aligned with the name |
| Card title | `headline` | |
| Section header | `title3`, semibold | was `headline`. Stronger than a card's title, because a header is *above* cards. |
| Eyebrow | `caption`, bold, tracked (Latin only; `tracking(isArabic:)` already returns 0 for Arabic) | |
| Meta and secondary | `footnote`, `textSecondary` | |
| Every number that ticks or aligns | `.monospacedDigit()` | already the rule |

### 4.3 Spacing and shape

- **Page margin by class:** `AppSpacing.homePageMargin(_ class:)` returns 16 / 24 / 32 (`lg` / `xl` / `xxl`). **Card inner padding:** compact 16 (`lg`), medium and wide 24 (`xl`). **Gap from section header to content:** `sm` (8). Only existing tokens are used, and nothing is a literal.
- **Shape rule (written into `AppMetrics.swift`):** cards `AppRadius.lg` (18). Tiles inside cards (strip tile, moon tile, icon tile) `AppRadius.md` (12). Chips and pills `AppRadius.pill`. Shortcut glyphs are circles. **All of them are `.continuous`, stated explicitly** in `appCard` and the tile helper, not left to a default.
- **Elevation, one rule (D4):** `appElevation(.card)` drops its shadow. Cards are `surface` plus a hairline in both appearances, which matches the dark mode we have today and the grouped-cell look of the references. The hero has no hairline and no shadow; its ramp is the edge. `.sheet` and `.popover` are unchanged.

### 4.4 Components (new or reshaped)

| Component | Where | Replaces |
|---|---|---|
| `HomeWidthClass` and `AppBreakpoint.homeWidthClass`, `homeWide = 860` | `Shared/Theming/Domain/AppBreakpoint.swift` | `homeBoardColumns`, `homeCardsPair` (deleted once there are no callers) |
| `HomeSectionKind.span(in:)` → `HomeSectionSpan { full, half }` | `ThawabForGod/Features/Home/Domain/HomeSectionKind.swift` | `canPair` |
| `HomeFlowPlan` (pure: kinds, spans, class → rows and columns, plus the scroll-anchor fallback) | `ThawabForGod/Features/Home/Domain/HomeFlowPlan.swift` | `pairedRows`, `flowingSections`, so the layout's decisions are testable |
| `HomeFlowLayout: Layout` and `.homeSpan(_:)` (`LayoutValueKey`, `nonisolated`) | `ThawabForGod/Features/Home/Views/Layout/HomeFlowLayout.swift` | the three branches in `HomeView.stack` |
| `HomeCard` (padding by class, `appCard`, optional eyebrow, trailing `chevron.forward`, press style). **Created in T15.** | `ThawabForGod/Features/Home/Views/Components/HomeCard.swift` | ad hoc `.padding().appCard()` |
| `HomeCardButtonStyle`: scale 0.98 on press-in, about 120 ms ease-out, opacity only under Reduce Motion. **Created in T15.** | `ThawabForGod/Features/Home/Views/Components/HomeCardButtonStyle.swift` | `.buttonStyle(.plain)` on cards |
| `HomeSectionHeader` (title, optional trailing accessory). **Created in T15.** | `ThawabForGod/Features/Home/Views/Components/HomeSectionHeader.swift` | the shortcuts and recent-activity headings |
| Hero: `PrayerHeroHeadline`, `PrayerHeroDay` (strip, filled and tinted tiles), `NightTimeChips`, and `HeroArrangement { stacked, split }` | `ThawabForGod/Features/Home/Views/Sections/NextPrayerCard*.swift` | the internals of `NextPrayerCard` (the type name, its `home.nextPrayer` identifiers and its tap stay) |
| `ShortcutGrid` (pure column rule: n ≤ 5 → n columns on compact, ≤ 6 on medium; half width on wide → 5; list at AX sizes) | `ThawabForGod/Features/Home/Views/Sections/ShortcutsSection.swift` | the adaptive `LazyVGrid` |
| `RecentActivityRow`: edge-bleeding scroller on compact, `ViewThatFits` (equal grid, else scroller) on medium, vertical list at wide half width | `ThawabForGod/Features/Home/Views/Sections/RecentActivitySection.swift` | the fixed scroller |
| `MoonOccasionsCard` (its heading stays `homeSectionIslamicCalendar`, one label per intent; "Moon and occasions" in the wireframes describes the card and is not its label) | `ThawabForGod/Features/Home/Views/Sections/IslamicCalendarSection.swift` | the card that repeats the dates |
| `HomePreviewMatrix` (DEBUG): a seeded `HomeViewModel` with a fixed clock, calendar VM, store; `variants(width:language:scheme:typeSize:)` | `ThawabForGod/Features/Home/Views/Preview/HomePreviewMatrix.swift` | four copies of preview setup |

The `DayRampBackground` glow (P5) gets a `showsGlow: Bool = true` parameter. **Home passes `false`.** The widget and the notification artwork keep theirs unless the owner decides otherwise, because changing a shared drawing silently changes two other surfaces.

---

## 5. Tasks

Legend: **[C]** Claude, **[X]** Codex. Every task ends with clean iOS (iPhone 17 simulator) and macOS builds (warnings count as failures), its tests passing, and its box ticked. A task edits only the files it lists. `AppContainer.swift` is not touched by any task.

**UI task definition of done**, which applies to every task marked 🖼:

1. **`#Preview`s through `HomePreviewMatrix`** at **390 (compact), 700 (medium) and 1100 (wide)** points wide, each in **English (LTR)** and **Arabic (RTL, Arabic-Indic digits, `.arabic` language)**. Plus **dark** for at least the compact pair, and **accessibility sizes**: AX3 at compact, plus **AX5 at compact and at wide** (the AX override in §3.8 must hold at every width). Width is set with `traits: .fixedLayout(width:height:)` (iOS 17 / macOS 14), never a device.
2. Rendered and looked at, through Xcode's RenderPreview or the canvas, at 100 %. Nothing truncates that shouldn't, no tile is misaligned, and nothing sits unmirrored in RTL.
3. Slop pre-flight, counted: 1 accent hue; radii only from §4.3; 0 literal colours, sizes or spacings; 0 duplicate labels for one intent; 0 gradients without the ramp's reason.
4. Strings through `L10nKey` with **both** translations in the same commit; numbers through `LocalizationManager`.

All paths are repo-relative. App sources live under `ThawabForGod/`, shared sources under `Shared/`, unit tests under `ThawabForGodTests/` and UI tests under `ThawabForGodUITests/`.

| | # | Owner | Task | Files | Acceptance | Deps |
|---|---|---|---|---|---|---|
| ☑ | **T1** | [C] | Width classes | `Shared/Theming/Domain/AppBreakpoint.swift` (`HomeWidthClass`, `homeWidthClass`, `homeWide`), `ThawabForGodTests/Theming/{AppBreakpointTests,AppBreakpointDuoTests,HomeWidthClassTests}.swift` | Pure function, `nonisolated`, Foundation only. Tests pin **every row of §3.1's table** by name ("Mac default is wide, 20 pt above the line", "Duo cover compact, 14 below"), each at sidebar widths **180, 220 and 320** where a sidebar applies. AX → compact at 1400. Boundaries 479.9, 480, 859.9, 860. The old `homeBoardColumns` and `homeCardsPair` stay until T5 removes their callers. **Done: `HomeWidthClass` + `homeWidthClass`/`homeWide = 860`; `HomeWidthClassTests` pins every §3.1 row at sidebars 180/220/320 and the boundaries.** | – |
| ☑ | **T2** | [C] | Sidebar default by window width (D2) | `ThawabForGod/App/MainSplitView.swift`, `Shared/Theming/Domain/AppBreakpoint.swift` (`sidebarStartsVisible(windowWidth:)`), `ThawabForGodTests/Theming/SidebarDefaultTests.swift` | The window is measured **outside** the `NavigationSplitView` and above `.id(selectedTab)` (§3.1). Window < 700 → starts `.detailOnly`, and the toggle stays reachable. The default is reapplied **only on crossing** 700, so a user's open or close survives other resizes. The pure rule and the crossing logic are tested at 626, 699, 700, 720, 744 and 890. Paths on every coordinator survive a toggle. Manual check: iPad simulator in portrait and in a ⅔ split, and the Mac at 720. The Duo is checked with RocketSim if it is installed, and otherwise goes on T12's manual list. **Done: `sidebarStartsVisible`/`sidebarVisibilityChange` and the sidebar-width constants; `MainSplitView` measures the window outside the split view with `onGeometryChange`; manual iPad/Mac/Duo checks still to do (T12).** | T1 |
| ☑ | **T3** | [X] | Preview harness<br>Added fixed seeded Home and hero previews with a ready-state test. | `ThawabForGod/Features/Home/Views/Preview/HomePreviewMatrix.swift` (DEBUG), `ThawabForGod/Features/Home/HomeViewModel.swift` (a `#if DEBUG` seed in the same file, because the seeded properties are `private(set)`), preview blocks in `ThawabForGod/Features/Home/Views/HomeView.swift` and `ThawabForGod/Features/Home/Views/Sections/NextPrayerCard.swift` | **Deterministic and ready on first render.** The harness builds the VM with in-memory fakes and a fixed clock. It calls `reload(coordinates:)` synchronously, as the hero preview already does, and then `seedForPreview(placeName:continueReading:recentActivities:)`. Previews never call `start()`, wait on an async load, or tick. Seeds: a Cairo place with zone and name, a night, an event day, continue reading, three activities, an **after-Isha** clock, an **unavailable** day and **no city**. Variants for width × language × scheme × type size. Arabic sets `.arabic` and Arabic-Indic digits through `LocalizationManager` (no hand-set `\.locale`). No network, no CoreLocation, no TipKit datastore errors. A unit test asserts the seed leaves `phase == .ready` and the lists non-empty. | – |
| ☑ | **T4** | [C] | Tokens | `Shared/Theming/Domain/{AppTextStyle,AppMetrics,DayRamp}.swift`, `Shared/Theming/UI/{AppFont,AppCard,AppElevation,DayRampBackground,Theme}.swift` | `.display` scales with Dynamic Type (preview at xS…AX5). `homePageMargin` by class. `appCard` and a tile helper use `.continuous` explicitly. `.card` has no shadow (D4). `DayRamp.Ink.onRail`: contrast ≥ 4.5:1 on cream, checked with the contrast skill. `DayRampBackground(showsGlow:)` defaults to `true`, so **the widget's previews render byte-identical** to before (checked side by side). Theming previews updated. **Done: `.display` (40, relative to `.largeTitle`), `homePageMargin`, continuous `appCard` + `appTile`, `.card` shadowless, `Ink.onRail` (~14:1, tested), `DayRampBackground(showsGlow:)` defaulting to `true`.** | – |
| ☑ | **T15** | [C] | Home components 🖼 | `ThawabForGod/Features/Home/Views/Components/{HomeCard,HomeCardButtonStyle,HomeSectionHeader}.swift`, `ThawabForGodTests/Home/HomeCardTests.swift` | `HomeCard`: padding by class from T4, `appCard`, an optional eyebrow, an optional trailing `chevron.forward` (mirrors in RTL), and the whole card one accessibility element with the button trait and the caller's hint. `HomeCardButtonStyle`: scale 0.98 on press-in, about 120 ms ease-out, and opacity only under Reduce Motion (preview with `\.accessibilityReduceMotion`). `HomeSectionHeader`: `title3` semibold and an optional trailing accessory. Pure `HomeCard.padding(for:)` is unit-tested per class. Previews per the DoD, including a long Arabic eyebrow at AX5. **Done: `HomeCard` (+ `\.homeWidthClass` env, `padding(for:)`), `HomeCardButtonStyle`, `HomeSectionHeader`, `HomeCardTests`; previews at 390/700/1100 × EN/AR + one dark, not yet rendered.** | T3, T4 |
| ☑ | **T16** | [X] | Localization keys<br>Added seven bilingual keys, updated Arabic progress, and covered the catalog. | `Shared/Localization/Domain/L10nKey.swift`, `Shared/Resources/Localizable.xcstrings`, the catalog test | **The only task that adds keys.** Keys: `tipHomeCustomizeTitle` / `Message`, `homeLocationFallback` ("Current location" / "الموقع الحالي"), `prayerTimesUnavailableHint`, `nextPrayerTomorrowEyebrow` (format), `homeReadingPlace` and `homeActivityPlace` (formats for P19), and `activity_progress` AR changed to "⁦%1$@⁩ من ⁦%2$@⁩". Reused, not duplicated: `homeCustomizeTitle` for the toolbar button and the context menu, `prayerSettingsTitle` for the unavailable action, `homeSectionIslamicCalendar` for the calendar card. Both languages resolve (catalog test). **Removals are not here**: T6 deletes the tomorrow-tip keys together with their only user. | – |
| ☑ | **T5** | [C] | Flow layout 🖼 | `ThawabForGod/Features/Home/Domain/{HomeSectionKind,HomeFlowPlan}.swift`, `ThawabForGod/Features/Home/Views/Layout/HomeFlowLayout.swift`, `ThawabForGod/Features/Home/Views/HomeView.swift`, `ThawabForGod/Core/Layout/FoldGeometry.swift` (doc: second caller), `Shared/Theming/Domain/AppBreakpoint.swift` (remove the old functions), `ThawabForGodTests/Home/{HomeFlowPlanTests,HomeLayoutTests}.swift` | `HomeFlowPlan` tests: compact all full; medium pairs only **adjacent** halves and never reorders; wide deals by index; empty sections are dropped before planning; and the **scroll-anchor fallback** (§3.7 rule 4) when the anchored section disappears. Class from `onGeometryChange`; `AnyLayout` switch; scroll targets and IDs as in §3.7, with the shipped mechanism recorded in the file's doc comment. Fold: resolved with Home's own proxy (§3.4). The gutter is on the hinge at 626 and 890, LTR and RTL, through `foldOverride` previews; there is no gutter when the hinge is outside Home or would leave a column under half of `cardsPair`. D3 order change plus an updated `HomeLayoutTests` default. The `.task` loop is not restarted by a resize (a VM spy counts `start()`). VoiceOver order and rotation are asserted in **T13**. **Done: `HomeFlowPlan` + `HomeFlowLayout` (one layout type at every class, so identity holds without `AnyLayout`), `span(in:)` replaces `canPair`, D3, hinge gutter, `scrollTargetLayout` + `scrollPosition(id:)` shipped (to be confirmed on iOS 17 by T13), old breakpoint functions removed; previews written but not rendered.** | T1, T3, T4 |
| ☑ | **T6** | [C] | Hero (R1 content kept) 🖼 | `ThawabForGod/Features/Home/Views/Sections/NextPrayerCard.swift` (split into Headline, Day and Night files as needed), `ThawabForGod/Features/Home/Views/Sections/DayPrayerRow.swift`, `ThawabForGod/Features/Home/HomeViewModel.swift` (`stripTimes`), `ThawabForGod/Features/Home/Domain/NextPrayerState.swift`, `ThawabForGod/Features/Home/HomeTips.swift` (retire `HomeTomorrowsPrayerTip`, re-anchor `HomeHijriDateTip`), `L10nKey.swift` and catalog (**delete** `tipHomeTomorrow*` only), `ThawabForGodTests/Home/{HomeViewModelTests,HomeTipsTests}.swift` | **R1 checklist:** Hijri, city, name with countdown under it, six times, midnight and last third under them, tap pushes Today. City: the resolved name, else `homeLocationFallback`, so the meta row is **never** empty (§3.8). That limitation is recorded rather than fixed. The meta row is one line, wrapping at AX sizes, and the city arriving doesn't change the height. Eyebrow merges "tomorrow". Countdown in `.display`. Next = filled tile with `onRail` ink; current = tinted. **After Isha** per §3.8's exact rule. VM tests on the place's clock: Isha+1 s, 23:59, 00:00 and 02:00 for a manual Cairo place on a London clock, plus tomorrow uncomputable. Night stays tonight's throughout. **AX override** (§3.8): stacked hero, 3×2 strip and stacked chips **at every width** (previews at 1100 wide × AX5, EN and AR). `split` only when the class is wide. `chevron.forward` and press style through T15. No glow. The tomorrow tip and its `@Parameter`, reporter method and keys are gone, and a test asserts no tip id `home_tomorrows_prayer` is registered. `home.nextPrayer` and `home.nextPrayer.time` are kept (prayer-times T14 smoke test). **Done: meta row, headline, display countdown and night chips in `NextPrayerCard*.swift`, filled-next/tinted-current tiles, `stripSchedule` turns the strip over after Isha on the place's clock, `split` at wide; tomorrow tip and keys deleted behind a `HomeTipID` registry; previews written but not rendered.** | T1, T3, T4, T15, T16 |
| ☑ | **T7** | [X] | Header, title, toolbar 🖼<br>Moved the greeting into navigation, added the localized Customize toolbar tip, and removed dead toolbar code. | `ThawabForGod/Features/Home/Views/HomeView.swift`, `ThawabForGod/Features/Home/Views/HomeHeader.swift`, `ThawabForGod/Features/Home/Views/HomeCoordinatorView.swift`, `ThawabForGod/Features/Home/HomeTips.swift` (add `HomeCustomizeTip`), `CLAUDE.md` (navigation paragraph) | The greeting is the nav title (large on iOS; the window title on the Mac, with the date as `navigationSubtitle`). There is exactly **one** title on screen. The date line and events are the first content row. The back button on Today, Qibla, Customize and the calendar is never the greeting, checked on the iOS 17 and 26 simulators and asserted in T13. The Customize toolbar button uses `homeCustomizeTitle`. `HomeCustomizeTip` follows §3.6: id `"home_customize"`, rule "opened ≥ 2", invalidated on dismiss or on opening Customize. The dead toolbar code is deleted. CLAUDE.md no longer claims a Qibla or Library toolbar on Home. | T6, T16 |
| ☑ | **T8** | [X] | Shortcuts 🖼<br>`ShortcutGrid` balanced columns (5/6/5, no orphans) and an AX list, top-aligned two-line labels, Customize in the context menu, calendar shortcut off by default; previews written, not rendered. | `ThawabForGod/Features/Home/Views/Sections/ShortcutsSection.swift`, `ThawabForGod/Features/Home/Domain/HomeShortcut.swift` (`islamicCalendar.defaultVisibility = false`), `ThawabForGodTests/Home/{HomeLayoutTests,ShortcutGridTests}.swift` | The pure column rule is tested for n = 1…6 by class, with no single orphan in a row for n ≤ 6. Cells are top-aligned; labels reserve two lines; the circles line up in the Arabic preview with "أسماء الله الحسنى". **AX at every width**: list rows, the label wrapping freely, a minimum of 44 pt on iOS and 28 on the Mac, previewed at 390 and 1100 × AX5 × AR. The context menu reads `homeCustomizeTitle`. No header link. Default for uncustomized users: no calendar shortcut (stored layouts unchanged, tested). | T5, T7, T15, T16 |
| ☑ | **T9** | [X] | Recent activity 🖼<br>Edge-bleeding scroller, medium grid-or-scroller, wide list card, `homeActivityPlace`, and derived `visibleRecentActivities` with tests; `HomeView` still passes `recentActivities` (wiring left to T11). | `ThawabForGod/Features/Home/Views/Sections/RecentActivitySection.swift`, `ThawabForGod/Features/Home/HomeViewModel.swift` (derived list), `ThawabForGodTests/Home/HomeViewModelTests.swift` | Compact scroller bleeds to **both** screen edges (`contentMargins(.horizontal, …, for: .scrollContent)` plus `scrollClipDisabled()`); the first chip aligns with the page margin in LTR and RTL. Medium: equal grid when it fits, otherwise the scroller. Wide: vertical list. **Dedupe is derived, never stored.** `recentActivities` stays the full loaded list, and a computed `visibleRecentActivities` drops the Quran item only while `layout.visibleSections` contains `.continueReading` **and** `continueReading != nil`. VM tests: both present → one; the section hidden → the Quran chip returns; shown again → hidden again; `reloadLayout()` both ways with no reload of activities; no reading position → the chip stays. Arabic reads "١٠ من ٣٤". | T5, T6, T15, T16 |
| ☑ | **T10** | [X] | Moon and occasions card 🖼<br>`HomeCard` with occasion or Hijri month and year leading, no dates or accent, a tokenised moon tile, and a new-moon limb below 3 %; previews written, not rendered. | `ThawabForGod/Features/Home/Views/Sections/IslamicCalendarSection.swift`, `ThawabForGod/Features/Calendar/Views/MoonView.swift` (new-moon limb only) | The occasion line leads when there is one, otherwise the Hijri month and year. **No Gregorian date and no repeated Hijri date.** No accent on content text. The heading stays `homeSectionIslamicCalendar`. The moon tile uses tokens (md radius, no literals). At illumination < 3 % the moon draws its limb, so it is never a black disc (preview at 0 %, 2 %, 50 % and 100 %). Adopts `HomeCard`. | T5, T15 |
| ☑ | **T11** | [X] | Continue reading, states, cleanup 🖼<br>Adopted HomeCard, added the hero loading state and unavailable settings action, and cleared scoped literals. | `ThawabForGod/Features/Home/Views/Sections/ContinueReadingSection.swift`, `ThawabForGod/Features/Home/Views/HomeView.swift` (`StatusNotice` → hero placeholder and unavailable with action), `ThawabForGod/Features/Home/Views/HomeHeader.swift`, `ThawabForGod/Features/Home/Views/HomeCoordinatorView.swift` (pass `showPrayerSettings`) | Adopts `HomeCard`. The `place` strings use `homeReadingPlace` and `homeActivityPlace` (P19). The loading placeholder has the hero's shape and doesn't change the page's height on arrival. Unavailable copy is as in §3.8: the hint says the change *may* help, and the test asserts only that `prayerSettingsTitle` opens the sheet. Run from the repo root, a `grep -rnE` under `ThawabForGod/Features/Home` for the four literal patterns `spacing: [0-9]`, `padding\([0-9]`, `cornerRadius: [0-9]` and `frame\(width: [0-9]` finds nothing. | **T7** (same three files), T6, T15, T16 |
| ☑ | **T13** | [X] | UI tests: navigation, layout, VoiceOver, resize | `ThawabForGodUITests/Home/{HomeNavigationTests,HomeLayoutTests}.swift`, existing `ThawabForGodUITests/PrayerTimes/PrayerTimesSmokeTests.swift` | In `-screenshotMode` (deterministic: in-memory store, fixed clock, as the prayer-times smoke tests do). **Navigation:** Home → hero → Today → back shows a chevron or "Home", never the greeting; Customize from the toolbar; a shortcut opens its screen. **VoiceOver order:** the accessibility elements' order equals the section order at compact on iPhone and at wide on an iPad simulator in landscape. **Resize:** on an iPad simulator, rotate portrait ↔ landscape (medium ↔ wide) with Recent activity scrolled to the top, and it stays the first visible section, and the countdown label keeps counting (no reset to the full window). The existing prayer-times smoke tests still pass. **Done: `HomeNavigationTests` (hero → Today, toolbar → Customize, Qibla shortcut, calendar card; each back button is a bare chevron and returns Home), `HomeLayoutTests` (VoiceOver order at compact on iPhone and wide on iPad landscape; rotation), and a shared `HomeUITestSupport.swift`. Green on iPhone 18 Pro (iOS 27.0) and iPad (A16) (iOS 18.6), smoke tests included. iOS 17 is not installed, so 18.6 is the oldest checked, which also covers T5's `scrollPosition(id:)` on a custom layout. Outside the listed files, by necessity: (1) `HomeView.swift`: every flow child is an accessibility container with a stated sort rank and a `home.section.<kind>` identifier (`homeReadingPosition`). At wide, VoiceOver read the page by position (Recent activity's heading before the calendar). The test fails when the rank is inverted. (2) `NextPrayerCardHeadline.swift`: the countdown gets `home.nextPrayer.countdown`, and the combined headline gets `home.nextPrayer.headline`. Without that it inherited `home.nextPrayer.time`, and the smoke test was already failing on two matches before T13. (3) `HomeFlowLayout.swift`: doc comments only. Findings: (a) **Open: VoiceOver announces the back chevron as the greeting** ("Good morning") on both runtimes. `.toolbarRole(.editor)` hides the title only visually, because UIKit keeps the previous title as the accessibility label. The test records it as a non-strict `XCTExpectFailure`; this is for T12 to fix or file. (b) Rotation scenario adjusted: on an iPad Home is about one screen tall (portrait does not scroll), and Recent activity is last, so it can never reach the top. That is true at XXXL too. The test scrolls as far towards it as Home goes, then asserts that after each turn the first visible section is unchanged, Recent activity stays on screen and the countdown is unchanged. The screenshot clock is stopped, so "keeps counting" is T5's `start()` spy.** | T5–T11, T15 |
| ☐ | **T12** | [C] | Verification pass | `docs/redesign/home/VERIFY.md` (findings), screen recordings in the scratchpad (not committed) | Simulator matrix: iPhone 17 portrait and landscape; iPad (A16) full, ½ and ⅓ split, portrait and landscape; **Duo** cover and inner (RocketSim poses if installed, otherwise posed by the owner and listed as manual) with the sidebar at 180 and 320; Mac window dragged 720 → full screen and back. Each in light, dark, EN, AR, AX3 and **AX5**. One **recording per resize path** watched in real time and frame by frame: no flash, no section jumping out of view, countdown never resets. Full test suite green, T13 included. Findings fixed or filed. | T13 |
| ☐ | **T14** | [C] | *Deferred (D6), not scheduled:* "Now" card (time-aware adhkar) | new `HomeSectionKind.nowSuggestion` (hidden by default), VM rule, card | Not started until the owner reopens D6 after the redesign ships. The rule would be a pure function of `NextPrayerState`; routes reuse `AppRoute.adhkar(categoryID:)` slugs. | – |

**Order (review item 2).** Each wave starts only when the previous one is merged. Within a wave, no two tasks share a file.

| Wave | Tasks | Shared files and how they are serialized |
|---|---|---|
| 1 | T1, T3, T4, T16 | T1 owns `AppBreakpoint.swift`, T4 the rest of `Shared/Theming`, T3 `HomeViewModel.swift` (DEBUG seed only), and T16 is the **only** writer of `L10nKey.swift` and the catalog. |
| 2 | T2, T5, T15 | T2 and T5 both edit `AppBreakpoint.swift` (T2 adds, T5 removes): **T2 merges first**. |
| 3 | T6 | Runs alone: it touches `HomeViewModel.swift`, `HomeTips.swift` and the catalog (deletion only). |
| 4 | T7 | Runs alone: it owns `HomeView.swift`, `HomeHeader.swift`, `HomeCoordinatorView.swift` and `HomeTips.swift`. |
| 5 | T8, T9, T10, T11 | Disjoint files. T11 is the only one on `HomeView`, `HomeHeader` and `HomeCoordinatorView`, after T7; T9 is the only one on `HomeViewModel.swift`, after T6. |
| 6 | T13, then T12 | T12 verifies what T13 asserts. |

T14 is not in the order (D6).

---

## 6. Decisions

| | Decision | Status |
|---|---|---|
| **D1** | Thresholds: compact < 480 ≤ medium < 860 ≤ wide | **Accepted.** The margins are pinned in T1's tests (§3.1). |
| **D2** | Sidebar starts hidden below a 700 pt window | **Accepted.** Without it the unfolded Duo (626-wide reading) gives Home a phone's width. |
| **D3** | `islamicCalendar` above `lastActivity` in the default order | **Accepted.** It affects only users who have never customized, and lets the two short cards pair. |
| **D4** | Cards drop the shadow (hairline only, both appearances) | **Accepted.** One elevation rule. |
| **D5** | The ramp glow off on Home only | **Accepted.** The widget and notification artwork keep theirs, and are a separate decision. |
| **D6** | T14 "Now" card | **Deferred** until the redesign ships. T14 is not in the order. |

Unchanged on purpose: R1's content and push, `HomeLayout`'s stored-arrangement rules, the user's section order, the 3×2 strip at accessibility sizes, the ramp as the hero's ground, Home's `NavigationStack` and coordinator, and the deep links.

---

## 7. Review disposition (`REVIEW.md`)

Every item is accepted. Where the review's premise was partly off, the reason says so and the plan carries the corrected version.

| # | Sev | Item | Verdict | Reason (where it now lives) |
|---|---|---|---|---|
| 1 | High | `HomeCard`, `HomeCardButtonStyle` and `HomeSectionHeader` have no owner | **Accepted** | New **T15** in wave 2 creates all three, with paths, a padding test and previews, before T6–T11 use them (§4.4, §5). |
| 2 | High | T7/T11 and T9/T10 share files and can't run in parallel | **Accepted** | Waves serialize every shared file. T11 depends on T7, and **T16** is the only key-adding task, so T9 and T10 never touch the catalog (§5 Order). |
| 3 | High | The tips conflict with the new surfaces; "shown once" is undefined | **Accepted** | The tomorrow tip does explain the old grey strip and is retired in T6. The Hijri tip's copy is about Umm al-Qura, not the header, so it stays and is only re-anchored. The customize tip gets a fixed id and rule (§3.6). |
| 4 | High | The 700 pt rule uses window width; the sidebar is 180–320; fold coordinates | **Accepted** | T2 measures the window outside the split view. Home's class comes from its own measured width, so sidebar width needs no estimate. `FoldGeometry` already returns frames in the caller's proxy space, so T5 resolves with Home's own proxy. Tests cover 180/220/320, 626/890 and RTL (§3.1, §3.4). |
| 5 | Med | `scrollPosition(id:)` targets, IDs and fallback undefined | **Accepted** | Targets, IDs, the disappearing-section fallback, a `ScrollViewReader` fallback if a custom `Layout` won't register, and a rotation UI test (§3.7 rule 4, T5, T13). |
| 6 | Med | After Isha: night tie, place-local midnight, uncomputable tomorrow | **Accepted** | Exact rule on the place's clock, the night always tonight's, today's strip kept when tomorrow is uncomputable, and tests at Isha+1 s, 23:59, 00:00 and 02:00 Cairo-on-London (§3.8, T6). |
| 7 | Med | City may be `nil` offline; the caption at AX sizes | **Accepted** | A "Current location" fallback, recorded as an existing R1 limitation rather than hidden. The meta row wraps at AX sizes so the caption never truncates (§3.8, T6, T16). |
| 8 | Med | AX override undefined at wide widths | **Accepted** | One rule: at an AX size the class is compact everywhere, so the hero is stacked, the strip 3×2, the chips stacked and the shortcuts a list. Verified at AX5 with long Arabic and VoiceOver order (§3.8, T6, T8, T12, T13). |
| 9 | Med | The dedupe would mutate stored state and not restore the chip | **Accepted** | The source list is kept, and the visible list is computed from layout visibility and reading availability, with toggle and reload tests both ways (T9). |
| 10 | Med | Preview seeding is impossible through `private(set)` async state; VoiceOver and resize assertions have no task | **Accepted** | A DEBUG seed in `HomeViewModel.swift` and synchronous readiness (T3). VoiceOver order and resize moved into **T13**, which now runs before T12 (§5). |
| 11 | Low | Paths miss the source root; T11's grep; T8's test path | **Accepted** | Every path in §4.4 and §5 is repo-relative, T11's grep targets `ThawabForGod/Features/Home`, and T8 lists `ThawabForGodTests/Home/HomeLayoutTests.swift`. |
| 12 | Low | "Prayer settings" can't fix a polar day | **Accepted** | Keep the action. A hint line says changing location or method *may* help, and the test asserts only that the sheet opens (§3.8, T11). |

---

## 8. Addendum A: glass surfaces (T17–T19)

**Status: proposed** (2026-12-09), at the owner's request. No code has changed. Scope: the shortcuts, the Continue reading card and the Recent activity card get a glass surface tinted with the accent, and Recent activity's progress becomes a ring. **The hero is out of scope.** Its ramp, its countdown rail and its strip stay exactly as T6 left them, and no `NextPrayerCard*.swift` file is in any list below.

### 8.1 What this overrides in §3–§5

| Where | Before | After |
|---|---|---|
| §4.3 D4 (elevation) | Every card is `surface` plus a hairline | Shortcut tiles, Continue reading and Recent activity use `appGlass` (T19). The hero, the Moon and occasions card and the sheets keep D4. See D9. |
| §4.1 (accent) | Accent means action, active or progress, and never a ground | One more use: a **surface tint**, only at the `AppGlassTint` steps (T19), and never on text. Content text stays `textPrimary` and `textSecondary`. See D8. |
| §4.4 `ShortcutGrid` and T8 | Circles, n ≤ 5 columns by count, and at wide a half-width card holding them | Tiles, columns by **available width**, at least 2 (T17). No card around the grid at any width, because glass inside glass is a smear and not a surface. The AX list stays. |
| §4.4 `RecentActivityRow` and T9 | A linear `ProgressView` under the place line | A ring, with the count beside it (T18). The arrangements per class (edge scroller, grid or scroller, list) are unchanged. |
| §5 order | Wave 6 is T13, then T12 | T12 waits for T18 and also covers this addendum (§8.4). |

### 8.2 Decisions

| | Decision | Status |
|---|---|---|
| **D7** | Glass in the content layer | **Accepted (owner).** Apple's guidance puts Liquid Glass on the navigation layer that floats over content, and Home's page is a flat `background`, so the glass has nothing to refract and may read as a tinted translucent fill. That is recorded, not argued. The mitigation is structural: every glass surface goes through one modifier, so going back to D4 is a one-line change in `AppGlass.swift`. T19's previews and T12's on-device pass are where it gets judged. |
| **D8** | Accent as a surface tint | **Accepted, bounded.** It is still one hue, so anti-slop law 2 holds. There are three opacity steps, all named tokens, and the contrast test (T19) is the thing that fixes their values. A tint never carries meaning. Nothing reads it as state, and VoiceOver never mentions it. |
| **D9** | Moon and occasions card: glass or D4? | **Open, the owner decides.** It is not in the brief, so it stays D4. At medium it pairs with Continue reading, which puts a glass card beside a solid one. T18's 700 pt previews show that pair so the owner can decide by looking, and joining it later is one argument in `IslamicCalendarSection.swift`. |
| **D10** | A lone last tile in the shortcut grid | **Accepted.** With 2 columns, an odd count leaves one tile under a full row, which is P8's orphan again. The last tile in a one-tile row spans the row. Balancing columns, as T8 did, can't help when the width allows only two. |

### 8.3 Tasks

Legend and done-ness as in §5: **[C]** Claude; clean iOS (iPhone 17 simulator) and macOS builds with warnings counted as failures; tests passing; a task edits only the files it lists; `AppContainer.swift` is untouched. Each task is 🖼, so the §5 UI definition of done applies, with this preview set:

- **Every task:** 390, 700 and 1100 pt, each in **English** and **Arabic** (RTL, Arabic-Indic digits), each in **light** and **dark**: 12 previews through `HomePreviewMatrix`. Width is set with `traits: .fixedLayout(width:height:)`.
- **Glass and fallback:** the glass path is rendered on an iOS 26+ canvas. The material and solid paths are forced through T19's DEBUG override (`\.appGlassRenderingOverride`), because a 26 canvas never takes the fallback on its own.
- Extras per task are listed in its row.

Slop pre-flight (§5 DoD 3) gains one pattern. Run from the repo root, `grep -rnE 'opacity\([0-9.]'` over the files a task lists finds nothing new. Tint opacity comes from `AppGlassTint` and nowhere else.

**No new localization keys are expected.** The ring reuses `activity_progress`. If a task does need a key, it adds the key and both translations in the same commit. T16's single-writer rule existed for parallel waves, and these three run one after another.

| | # | Owner | Task | Files | Acceptance | Deps |
|---|---|---|---|---|---|---|
| ☑ | **T19** | [C] | Shared glass modifier 🖼<br>`appGlass`, `AppGlassRendering.resolve`, `AppGlassGroup` (the `GlassEffectContainer` wrapper) and the DEBUG override. **The contrast test settled the tints at 0.04 / 0.07 / 0.10**, not the proposed 0.06 / 0.10 / 0.14, because an amber glyph falls under 3:1 above about 0.11. **Open finding:** light `TextSecondary` is 4.48:1 on the bare page, so no tint step can reach 4.5 (about 3.9 at `strong`). It is recorded as a `withKnownIssue` and needs a token decision from the owner. Previews written, not rendered. | `Shared/Theming/UI/AppGlass.swift` (new), `Shared/Theming/Domain/AppMetrics.swift` (`AppGlassTint` steps), `ThawabForGodTests/Theming/AppGlassTests.swift` (new) | **API:** `.appGlass(tint: AppGlassTint = .none, radius: CGFloat = AppRadius.lg)`, a continuous rounded rectangle. **Three renderings**, chosen by a pure `nonisolated` resolver, `AppGlassRendering.resolve(isGlassAvailable:reduceTransparency:increasedContrast:) -> .glass / .material / .solid`:<br>• **`.glass`:** under `if #available(iOS 26, macOS 26, *)`, `.glassEffect(.regular.tint(theme.accent.opacity(step)), in: shape)`. Not `.interactive()`, because press feedback stays `HomeCardButtonStyle` on every path, so the three renderings press alike. Callers that draw several glass shapes wrap them in `GlassEffectContainer` (T17's grid).<br>• **`.material`** (iOS 17–25, macOS 15): `.ultraThinMaterial` in the shape, the accent at the same step over it, and the `separator` hairline, because a material on a flat page has no edge of its own (the AppCard argument).<br>• **`.solid`:** exactly `appCard()`, D4's surface and hairline, with **no tint**, because an opaque wash would be a new colour. Chosen whenever `accessibilityReduceTransparency` is on, and also under Increase Contrast (`colorSchemeContrast == .increased`), whose reader is asking for the same thing.<br>**Tokens:** `AppGlassTint { none, faint, soft, strong }` with opacities in `AppMetrics.swift`. The proposed values are 0.06, 0.10 and 0.14, and the contrast test settles them.<br>**Contrast, tested:** the resolver is tested over all three inputs. A WCAG luminance helper (local to the test, as in `ReaderContrastTests`) composites the `strong` step over `background`, in light and dark, for **every `AccentPalette`**, and asserts `textPrimary` ≥ 4.5:1, `textSecondary` ≥ 4.5:1 and the accent glyph ≥ 3:1 (non-text, WCAG 1.4.11). The glass path can't be computed, so it is checked with the contrast skill on the rendered iOS 26 previews and recorded in the PR.<br>**Platform:** compiles for the app, the widget and the notification extension (`Shared/` imports SwiftUI only). No `#if os`, because `#available` covers both platforms.<br>**Previews**, beyond the set: one card per rendering × light/dark × each tint step, and the same card with `\.accessibilityReduceTransparency` on. | – |
| ☑ | **T17** | [C] | Shortcuts as glass tiles 🖼<br>Width-based `ShortcutGrid` (minimum tile 140, gap 12), `Row.spanning` for D10, glass tiles in `AppGlassGroup`, an AX list as one untinted glass card, and `HomeShortcut.tint` by declaration order. There is no 8-shortcut preview, because only six shortcuts exist; the tests cover counts 1…8. T13's navigation UI tests pass unchanged. Previews written, not rendered. | `ThawabForGod/Features/Home/Views/Sections/ShortcutsSection.swift`, `ThawabForGod/Features/Home/Domain/HomeShortcut.swift` (`tint: AppGlassTint`), `ThawabForGodTests/Home/ShortcutGridTests.swift` | **Tile:** the glyph in `accent` at the leading top, the label under it in `textPrimary`, `subheadline` semibold, with two lines reserved so a row's tiles are one height. `appGlass(tint: shortcut.tint, radius: AppRadius.lg)`, and `.homeCard` press style. The whole tile is one accessibility element with the button trait, labelled with the shortcut's title and the glyph hidden. The existing identifiers and the "Customize Home" context menu are kept, so T13's shortcut test passes unchanged.<br>**Tint:** one step per shortcut, cycled `faint, soft, strong` in `HomeShortcut` **declaration order**, never by grid position, so reordering or hiding shortcuts never recolours a tile. Two equal neighbours after a reorder are accepted (D8: the tint carries no meaning).<br>**Columns (pure, replacing T8's rule):** `ShortcutGrid.arrangement(count:availableWidth:minimumTileWidth:spacing:widthClass:isAccessibilitySize:)`. `columns = clamp(⌊(width + gap) / (minTile + gap)⌋, 2, cap(class))`, and never more than `count`. The caps are compact 3, medium 4 and wide 4. `minimumTileWidth` is a named constant (proposed 140), scaled in the view with `@ScaledMetric`, and the width is the grid's own measured width. Tests pin: 390 → 2, Duo cover 466 → 2, 700 → 4, the wide half-column at 1100 → 3, a minimum of 2 at the smallest compact width, `count` 1…8 at each, and **D10**: `rowSizes` with a one-tile last row reports it as spanning (no hole).<br>**No enclosing card at any width** (§8.1). At wide the header and grid sit in the half-width column on the page.<br>**AX sizes, at every width:** a list. It is one `appGlass` card (tint `.none`) holding rows separated by `separator` hairlines, never a glass row inside a glass card. Each row is glyph and label, the label wrapping freely, ≥ 44 pt tall on iOS and ≥ 28 on the Mac.<br>**Grouping:** the grid is in a `GlassEffectContainer` on the `.glass` path, so the system composites one effect, not eight.<br>The `opacity(0.10)` circle literal is gone.<br>**Previews**, beyond the set: 5 shortcuts (the D10 case) and 8; AR "أسماء الله الحسنى" on a 2-column phone; AX5 at 390 and 1100 in AR; material and solid at 390 EN/AR. | T19 |
| ☑ | **T18** | [C] | Continue reading and Recent activity on glass, progress ring 🖼<br>`HomeCardSurface` (default `.solid`) and `homeCardSurface(_:)` for the chips; `ActivityProgressRing` in clockwise LTR. The count sits beside the ring for adhkar and tasbih, and the Quran keeps its verse line with a bare ring. **`activity_progress` in English changed from "%1$@ / %2$@" to "%1$@ of %2$@"**, so VoiceOver reads "10 of 34" as the acceptance requires (a translation change, not a new key). The D9 pair is in the 700 pt Continue reading previews. Previews written, not rendered. | `ThawabForGod/Features/Home/Views/Components/HomeCard.swift` (`surface:`), `ThawabForGod/Features/Home/Views/Components/ActivityProgressRing.swift` (new), `ThawabForGod/Features/Home/Views/Sections/ContinueReadingSection.swift`, `ThawabForGod/Features/Home/Views/Sections/RecentActivitySection.swift`, `ThawabForGodTests/Home/{HomeCardTests,ActivityProgressRingTests}.swift` | **`HomeCard(surface:)`:** `.solid` (the default, `appCard()`) or `.glass(AppGlassTint)` (`appGlass`). The default keeps the Moon and occasions card and every other caller byte-identical (D9), checked side by side in their previews. Continue reading passes `.glass(.soft)`. Recent activity's compact chips and medium grid cells pass `.glass(.faint)` each. At wide, the one list card is glass and its rows are not.<br>**Ring:** `ActivityProgressRing`, a `ProgressView(value:total:)` drawn by a custom `ProgressViewStyle`, so the element keeps the system's progress semantics. The track is `separator` and the fill `accent`, with round caps, starting at 12 o'clock. It runs **clockwise in both directions**, with no `flipsForRightToLeftLayoutDirection`, because a ring is read as a dial and dials don't mirror (the compass pins LTR for the same reason). The rail's leading-edge rule (§3.3) is for bars. The diameter is `@ScaledMetric`. It is drawn only when `activity.fraction != nil`, and a complete ring is a full circle with no other change.<br>**The count is beside the ring, not inside it:** "١٠ من ٣٤" doesn't fit inside a ring that stays small without shrinking digits, and shrinking is the one thing AX asks us not to do. The count appears **once**, so the place line drops it for counted kinds and shows the subject alone (a fact stated once, P7), and the Quran kind keeps its verse line. At AX sizes the ring and count stack under the place line.<br>**VoiceOver:** the card stays one combined element. Kind, subject, then the value `activity_progress` ("10 of 34" / "١٠ من ٣٤", the user's digits), not a bare percentage, because the target is the information. A pure `ActivityProgressRing.accessibilityValue(value:total:l10n:)` is unit-tested in both languages, and Accessibility Inspector on the 390 previews confirms it, recorded in the PR.<br>T9's derived `visibleRecentActivities` and its dedupe are untouched. `home.continueReading` and T13's identifiers are kept.<br>The Continue reading glyph's `opacity(0.12)` literal goes through `AppGlassTint` or an `appTile` token.<br>**Previews**, beyond the set: a ring at 0, 3 of 34, 10 of 34 and 34 of 34; the medium pair (Continue reading beside the solid Moon and occasions card, for D9); AX5 at 390 in AR; material and solid at 390 EN/AR. | T19 |

### 8.4 Order and verification

| Wave | Tasks | Shared files |
|---|---|---|
| 7 | T19 | It owns `AppMetrics.swift` and the new `AppGlass.swift`. It starts after the R2 review fixes are committed. |
| 8 | T17 | It is the only writer of `ShortcutsSection.swift` and `HomeShortcut.swift`. |
| 9 | T18 | It is the only writer of `HomeCard.swift`, `ContinueReadingSection.swift` and `RecentActivitySection.swift`. |
| 10 | T12 | §5's verification pass moves here. |

T17 and T18 share no file and could run in parallel. They are serial because the owner asked for this order, and it means T18's medium previews see T17's grid.

**T12 gains rows for this addendum:**

- each glass surface on an **iOS 17 or 18 simulator** (material) and on **iOS 26+** (glass), and on the Mac at macOS 15 (material) where a macOS 15 machine is available;
- **Reduce Transparency** and **Increase Contrast** on, to confirm the solid path;
- one look at D7 on a device: whether glass on Home's flat page reads as glass;
- VoiceOver on a Recent activity card with a ring, in EN and AR.
