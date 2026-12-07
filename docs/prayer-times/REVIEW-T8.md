# T8 review: Today screen and push navigation

I found T8 with `git log --oneline` and read it with `git show 1f3c7c3` (`T8 + T5`). The commit bundles T8 with T5. These findings cover only T8's files:

- `TodayPrayerTimesView`
- `TodayPrayerTimesViewModel` and its tests
- `HomeCoordinator(+View)`, `HomeView` and `NextPrayerCard`
- `AppContainer` and `AppContainer+DeepLink`
- `AppSectionView`
- `DeepLinkRoutingTests`
- the deleted sheet, its view model and its tests
- the string catalog

I changed no code.

**Verdict:** every acceptance item is met in code, and the build and suite pass at this commit. Nothing blocks. Two Medium findings and four Low ones below.

## Findings

### Medium: Today freezes while it is on screen

`TodayPrayerTimesView` loads once, in `.onAppear` (`TodayPrayerTimesView.swift:49`). Nothing observable changes after that. Each row reads `clock.now` from inside `body`, through `standing(of:)` and `remaining(until:)` (`TodayPrayerTimesViewModel.swift:68–75`, view lines 125, 151 and 169). The clock is not observable, so those reads never trigger a redraw. While the page stays open:

- **The "in 2h 05m" captions stop counting.** Once their prayer has passed they still say "in …".
- **The "next" dot stays on a prayer that has already arrived.**
- **The page keeps the old day after midnight in the place's zone.** It shows yesterday's date, Hijri date and times until it is left and opened again.
- **It ignores a position Home resolves after it has loaded.** A deep link at cold launch is the likely case: Today loads from Home's starting coordinates, then Home's live fix lands and Today never follows it.

The deleted sheet had the same blind spot: it reloaded only when the selected day changed. So this is not a regression. But a sheet was a glance; a pushed page, which the deep link also lands on, is something a reader can leave open. Home already solves this with `clock.ticks(every:)` and a day check in `tick()`, and Today can follow the same pattern:

- redraw at least once a minute;
- reload when the place's day turns over;
- reload when Home's `coordinates` or `timeZone` change.

### Medium: the place's time zone is untested

The plan describes T8 as "a place-zone Today page", and T17 left the old sheet on the device zone because "T8 deletes it". So Today is the first day view whose time zone nothing else covers. The three VM tests all build the place as `.makkah` in `.gmt` (`TodayPrayerTimesViewModelTests.swift:24`), with a stub repository keyed by GMT midnight and the fixtures' GMT calendar. The place's zone and the calendar's zone are the same. If `load()` went back to `Calendar.current`, or to the zone-less `schedule(for:date:config:)`, all three tests would still pass.

One test in the style of `PlaceTimeZoneTests` would close this. Put Cairo on a London-zoned clock just after Cairo's midnight. Then check four things:

- `day` is Cairo's date;
- `hijriDate` was asked for in Cairo's zone;
- `timeZone` is Cairo's zone;
- the schedule was requested with Cairo's zone.

### Low: Today and Home decide the "City time" caption differently

Home has one rule, `HomeViewModel.captionName(for:zone:at:)`, exposed as `placeTimeCaptionName`. Today has a second one inline (`TodayPrayerTimesView.swift:33–35`), and the two differ in three ways:

- **Different reference zone.** Today compares against `TimeZone.autoupdatingCurrent`; Home compares against its calendar's zone.
- **Different instant.** Today compares the offsets at the start of the place's day; Home compares them at the current instant. On a day when only one of the two zones changes its clocks for DST, one screen shows the caption and the other does not.
- **Different fallback name.** For a manual pick with no name, Today shows the raw identifier ("Africa/Cairo time"); Home shows "Cairo time".

The `place` closure in `AppContainer` already reads from Home. Passing `home.placeTimeCaptionName` through it would leave a single rule.

### Low: the deep-link test does not check what was pushed

`prayerTimesPopsHomeBeforePushingToday` asserts only `path.count == 1` (`DeepLinkRoutingTests.swift:86`). It would catch a missing `popToRoot()`, because the count would then be 2. It would also pass if the link pushed some other destination. "Deep link lands on Today" is an acceptance item, so the test should check which destination was pushed. One way is a small coordinator hook that records the last destination; another is to compare against a path built with `.todayPrayerTimes`.

### Low: the new screen has no previews

`TodayPrayerTimesView` has no `#Preview` blocks. The acceptance's "night `nil` → night rows hidden with a note" is a view behaviour. The only evidence for it is the VM test that `night == nil`, plus reading the view's `else` branch. Four previews would make the states visible on the canvas, the same way the widgets use previews in place of view tests:

- ready with night times;
- night unavailable;
- `.unavailable`;
- Arabic with Arabic-Indic digits.

T10 adds previews for its own sheet, not for this screen.

### Low: the string catalog was rewritten in full

`Localizable.xcstrings` changes by 4,426 lines. I compared the parsed JSON before and after the commit:

- no key was added;
- no existing string changed;
- one entry was removed: `"OK"`, an auto-extracted literal that no Swift file uses now.

So it is formatting churn and has no functional effect, but it hides any real string change from review. Separately, the Home-screen quick action's title still uses `.prayerTimesSheetTitle` (`AppQuickAction.swift:74`), a key named after the deleted sheet. That is cosmetic: the key could be renamed when T15 touches the docs, or left alone.

### Note (not a T8 defect)

`CLAUDE.md` still describes the deleted UI in two places:

- the week-strip paragraph;
- the deep-link paragraph, where `.prayerTimes` pops because "the day sheet is a look at the day".

T15 owns `CLAUDE.md`. This is listed here so the update is not lost.

## Criteria checked

| Acceptance item | Result |
|---|---|
| Card tap pushes | ✅ `NextPrayerCard`'s button calls `open`, which is `coordinator.show(.todayPrayerTimes)`. The sheet flag, the binding and `.sheet` are gone. |
| Gregorian + Hijri dates | ✅ `l10n.dateString(day, in: timeZone)` and `HijriDateLabel`, both computed in the place's zone in `load()`. |
| City | ✅ when Home has a name: the manual name or a geocoded one. Absent otherwise, which matches T9's rule. |
| 6 times, midnight, last third | ✅ From `PrayerSchedule.times` and `.night`, formatted with `timeString(_:in:)`. |
| Night `nil`: rows hidden, with a note | ✅ in code (`nightUnavailableNote`). Not previewed (see above). |
| Whole day uncomputable: `.unavailable` | ✅ `load()` catches the throw. Tested. |
| Deep link lands on Today | ✅ Pops, then pushes `.todayPrayerTimes`. The test is weak (see above). |
| VM tests for all three states | ✅ Present. They do not exercise the place's zone (see above). |
| Delete `PrayerTimesSheet.swift` | ✅ Deleted, along with `PrayerTimesSheetViewModel` and its tests. No references remain. |
| No toolbar yet | ✅ As planned. T10 and T12 add it. |

Project rules: no Domain file was added or changed, the view model uses `@Observable`, the views use theme tokens and `appFont`, and every string goes through `L10nKey`.
