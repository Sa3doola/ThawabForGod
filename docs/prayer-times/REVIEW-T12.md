# T12 review: Month screen and Today's Calendar button

I found T12 with `git log --oneline` and read it with `git show 0e8592c` (`T12`). It covers:

- `PrayerMonthViewModel` and `PrayerMonthView` (new);
- `HomeCoordinator.Destination.prayerMonth` and its `HomeCoordinatorView` case;
- the Calendar toolbar item on Today;
- `AppContainer.prayerMonthViewModel()`;
- `TimeFormattingService.calendarNumberString` and `LocalizationManager.prayerMonthRange` (the REVIEW-T6 Medium);
- the sheet's new `onDismiss` reload;
- `PrayerMonthViewModelTests` (new).

I changed no code.

**Build and tests.** Another session was editing T13 files in the main working tree during this review, so I built `0e8592c` in a detached worktree. I copied in the git-ignored Quran data and page fonts. With those, the macOS build is clean and all 1,512 unit tests pass. A first run without the page fonts failed 7 Quran font tests; that was my setup, not T12. I didn't run the UI tests. The PLAN note claims only "focused VM and formatting tests".

**Verdict:** every acceptance item is present in code, and the REVIEW-T6 Medium is closed. But two things stop the screen working as described:

- On iOS, previous and next share one List row, which by SwiftUI's usual behaviour fires both. That would leave the month where it was.
- The view model is cached for the app's lifetime, so the screen can open on a month that doesn't contain today.

## Findings

### High: previous and next share one List row (iOS)

The two buttons are in a single `HStack` row inside `List`, with no `buttonStyle` (`PrayerMonthView.swift:13–27`). In an iOS `List`, a row with default-styled buttons is one tap target, and a tap anywhere in it triggers **every** button in the row. Here that means `goPrevious()` then `goNext()`, so the month moves back and forward again and the reader sees nothing happen. At a supported edge, only one of the two fires, so either chevron moves the month in the one available direction.

I haven't run this on a device. It is the standard SwiftUI `List` behaviour, nothing in the view overrides it, and nothing in the commit exercises it: the VM tests call `goNext()` directly and the previews can't tap. The Mac's `List` keeps buttons separate, so the macOS build may hide the problem.

**Fix:** `.buttonStyle(.borderless)` on both buttons, or move prev/next into the toolbar or a header outside the `List`. Then check by tapping each chevron on an iPhone simulator. This is also a good step for T14's smoke flow.

**Fixed:** The navigation header is outside the `List`, and both buttons use `.borderless`. `PrayerMonthChevronTests` tapped Next and Previous on the iPhone 18 Pro simulator and verified each heading change.

### Medium: the cached view model opens on a stale month and loses "today"

`AppContainer.prayerMonthViewModel()` builds the view model once and caches it for the app's lifetime (`AppContainer.swift`, `cachedPrayerMonthViewModel`). `AppSectionView` asks for it while building Home, so it is created at **launch**. `kind` is set once, in `init`, to the Hijri month containing that moment (`PrayerMonthViewModel.swift:35`). `load()` keeps `kind` and only recomputes `today`. Two things follow:

1. **Reopening shows the month last browsed.** Open the calendar, page three months ahead, go back to Today, and open it again: the screen is still three months ahead. Today isn't in it, so there is no highlight and `scrollToToday` does nothing.
2. **The launch month outlives the month.** iOS keeps the process alive for days. An app launched on the last day of a Hijri month and opened after the month has turned shows the previous month. Today isn't in it, so again there is no highlight or scroll, which fails "today highlighted + scrolled to" on a first open.

Also, `today` is set only in `load()`, so a screen left open across the place's midnight keeps highlighting yesterday. T8's review raised the same issue for Today, which now ticks.

**Fix:** decide what opening the screen means. If it means the month containing today, as the acceptance implies, then either:

- reset `kind` to the current month when the destination is pushed (for example, an `open()` called from `showCalendar`, separate from `load()`);
- or stop caching and build the view model per push, as the settings sheet does.

Add a test: build the view model, advance the clock into the next month, open the screen again, and assert that `month` contains `today`.

**Fixed:** `AppContainer` creates a new month model per push, held by that destination's `@State`. The view runs a place-zone day tick while open. Tests cover reopening in the next month and crossing the place's midnight.

### Low: `Text("—")` is a localizable literal

The placeholder for a day with no schedule is `Text("—")` (`PrayerMonthView.swift:106`). That is a `LocalizedStringKey`. Xcode has already extracted it into `Localizable.xcstrings` as a new key with an auto-generated comment. That change is sitting uncommitted in the main working tree, and it also strips the file's final newline.

**Fix:** `Text(verbatim: "—")`. It is a glyph, not a word, and the row's `accessibilityLabel` already says `.prayerTimesUnavailable`. Then discard the catalog change.

**Fixed:** The placeholder is verbatim text, and the extracted `—` catalog key was removed.

### Low: month names come from a new `DateFormatter` per call, in two places

The Gregorian month name is built with a new `DateFormatter` (locale, calendar, zone, `LLLL` template) in two places:

- `PrayerMonthView.monthTitle` (lines 69–77);
- `LocalizationManager.prayerMonthRange`.

Both run during the view's body, so each body evaluation allocates two formatters. And the two copies are a rule to keep in step. The T6 note asked for month names through `TimeFormattingService`. T12 moved the **digits** there (`calendarNumberString`) but left the names outside it.

The title is also assembled by interpolation, `"\(name) \(year)"`, so its word order is fixed in code rather than in the catalog.

**Fix:** add a cached, per-zone `monthName(_:in:language:)` to `TimeFormattingService`, beside its other per-zone formatters (T17), and use it from both places. Build the title from a format key.

**Fixed:** `TimeFormattingService.monthName(_:in:language:)` uses the existing locked zone cache. Both title and range call it; the title uses the Arabic and English `prayer_month_heading_format` key.

### Low: "today" is marked by colour alone, and the other rows lose their background

`.listRowBackground(viewModel.isToday(day) ? theme.accent.opacity(0.12) : Color.clear)` (line 47) causes two problems:

- **Colour only:** today is the 12%-tinted row and nothing more. VoiceOver says nothing about it, and the tint is faint at the lighter accents.
- **Clear rows:** every other row gets `Color.clear`, which removes the cell background in an inset-grouped `List`. The day rows then look different from the header rows in the section above. I found this by reading, not by rendering.

**Fix:** pass `nil` for ordinary rows, which keeps the default background. Mark today with something non-colour as well, such as a "Today" label or `.accessibilityAddTraits(.isSelected)` with an accessibility value.

**Fixed:** Ordinary rows pass `nil` for their background. Today's row has a localized, readable Today label as well as its tint.

### Low: redundant reloads

- **Sheet dismissal:** the sheet's `onDismiss` reloads Today and the month (`HomeCoordinatorView.swift`). Today is already reloaded by apply's step 3 (`reloadPrayerScreens`, REVIEW-T4). The month reloads in `onAppear` and on `.onChange(of: viewModel.config)` and `.onChange(of: viewModel.currentPlace)`. The `onDismiss` reload also runs after Cancel, when nothing changed. Each month reload is about 30 Adhan schedules on the main actor.
- **Place name:** `currentPlace` includes `name: home.placeName`, so a geocoded name arriving reloads the whole month.

**Fix:** drop the `onDismiss` reload, or limit it to an apply. If the month should follow settings while hidden, add it to `reloadPrayerScreens`. Compare coordinates and zone rather than the whole `PrayerPlace`.

**Fixed:** The sheet dismissal reload was removed. The month view watches a key containing only coordinates and time zone, so a place-name update does not recompute the month.

### Low: the header digit test passes on either half

`bothHeadersFollowSelectedArabicIndicDigits` asserts `text.contains("١٤") || text.contains("٢٠٢٦")`, plus `!text.contains("2026")`. That is weaker than it looks:

- **Gregorian header:** the `||` means a header with Arabic-Indic days but a Latin year other than 2026 would pass.
- **Hijri header:** only `1447` is checked, through "١٤". Nothing checks that its days (16, 14) are Arabic-Indic.

The test also lives in `PrayerMonthViewModelTests`, though it tests `LocalizationManager`.

**Fix:** assert that neither string contains any ASCII digit (`text.allSatisfy { !("0"..."9").contains($0) }`), and that each contains its expected Arabic-Indic year.

**Fixed:** The test lives in `LocalizationManagerTests` and checks both expected years and days, no ASCII digits, and both directional isolates.

## Criteria checked

| Acceptance item | Result |
|---|---|
| Rows | ✅ One row per civil day in the place's zone, from `GetPrayerMonthUseCase.month`: Gregorian date, Hijri date, six times on the place's clock. A day that can't be computed gets "—" with an unavailable label. Tested (29 or 30 rows, place zone requested). |
| Today highlighted + scrolled to | ⚠️ `isToday` compares civil-day starts in the place's zone. `scrollToToday` runs on appear and on every month change. Correct on a fresh view model, stale on a cached one (see Medium). |
| Prev / next | ⚠️ Disabled at the supported edges (`previous`/`next` are `nil`; tested at 1900 and 2077). On iOS the shared row may fire both (see High). |
| Toggle | ✅ `useCase.toggled(kind, today: clock.now)`: today if it is in the shown month, else the 1st. Tested both ways. |
| Header | ✅ `l10n.prayerMonthRange(month.otherCalendarRange, in:)` gives the range in the other calendar through `DateRangeText`, with isolates. |
| VM tests | ✅ 5 tests: rows and today in the place's zone, navigation and toggle, place and settings reload, edges, header digits. No test reopens the screen or crosses a month (see Medium). |
| REVIEW-T6 Medium: DateRangeText on the selected number system | ✅ Closed: `TimeFormattingService.calendarNumberString(_:system:)` (ungrouped, plain digits), reached through `LocalizationManager.calendarNumberString` with the live `numberSystem`. Both header forms are tested with Arabic-Indic selected; the test is weak (see Low). |
| After T10 (same toolbar and coordinator view) | ✅ A second `.primaryAction` item beside Settings. Settings is kept. |

Project rules:

- **Navigation:** the push goes through the coordinator (`coordinator.show(.prayerMonth)`), with no `NavigationLink(value:)` and no `.inspector`.
- **Imports and colours:** no Domain file imports SwiftUI; `TimeFormattingService` stays Foundation-only. Colours come through `theme`.
- **Strings:** user-facing strings are `L10nKey`s, except the `Text("—")` literal (see Low).
- **Calendars:** they are built in the place's zone, never `Calendar.current`, and the Hijri day offset reaches the month's use case.
