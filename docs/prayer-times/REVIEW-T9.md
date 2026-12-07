# T9 review: Home card (R1)

I found T9 with `git log --oneline` and read it with `git show 312412b` (`T9`). The commit also adds `STATUS.md` and ticks T9 in PLAN. These findings cover only T9's code:

- `HomeViewModel.night`
- `NextPrayerCard`: the Hijri line, the city label, `NightTimesStrip`, `NightTimeEntry` and the three previews
- the four new tests in `HomeViewModelTests`

I changed no code.

**Verdict:** every acceptance item is met in code, and nothing blocks. At `312412b`, with a clean tree, the macOS build has no warnings, and all 1,498 unit tests pass, including the iOS build the test run makes. That covers more than the PLAN note, which says only that "Home view-model tests" were run. I didn't run the UI tests.

There is one Medium, on which night the card shows after midnight; the acceptance list doesn't specify this. There are four Lows.

## Findings

### Medium: between midnight and Fajr the card shows the coming night, not the current one

`HomeViewModel.night` is `state.schedule.night` (`HomeViewModel.swift:155–159`). `NightTimes` is "between Maghrib and the following Fajr" of the schedule's day. At the place's midnight, `tick()` sees the civil day turn over and calls `refresh()`. From then until Fajr, `state.schedule` is the new day's.

So at 02:30, the reader is inside the night that began at yesterday's Maghrib. But the card's "Middle of the night" and "Last third of the night" belong to the night that begins at today's Maghrib, about 16 hours away. The same goes for the time format: it shows clock times only, so nothing tells the reader which night they are looking at.

That window is when the last third matters most: someone up before Fajr checking whether it has begun. The clock times differ from the current night's by the day-to-day drift. That is usually a minute or two at mid latitudes, but it grows toward the poles and around the solstices, and it is a different night either way.

The acceptance says only "night row" and "Night `nil` hidden", and R1 says "under them". So this is a gap in the specification, and T9 follows the plain reading.

Today has the same rule (`TodayPrayerTimesViewModel`, T8). Whatever is decided should apply to both screens, and probably to the widget if it ever shows night times. Possible rules:

- Before today's Fajr, show `night` from the previous day's schedule. `GetPrayerScheduleUseCase` already computes neighbouring days for the roll-over.
- Or label the night with the date it begins on.

Either way, add a test at 02:00 that pins the rule.

**Fixed:** Home and Today now show the previous day's night before today's Fajr and switch to today's night at Fajr. Both view models have a 02:00 test that also checks the switch.

### Low: the Hijri date now appears twice on Home

`HomeHeader` already draws the Hijri date beside the Gregorian one, from the same `viewModel.hijriDate` (`HomeHeader.swift:31`, the `DateLine` with its popover tip). The card now draws it again at the top of the headline. R1 asks for it on the card, so T9 is right to add it. But Home now shows one fact twice, a few points apart.

This is a design decision for the owner:

- drop the Hijri half of the header's `DateLine`;
- or keep the card's line only when the header isn't shown (the onboarding mini Home also uses `HomeHeader`);
- or accept the repetition.

**Fixed:** The header now shows only the Gregorian date. The Hijri date and its tip remain on the prayer card.

### Low: the card's bottom margin assumed the six markers were last

The comment at `NextPrayerCard.swift:70–72` gives the reason for the smaller bottom padding (`.md` rather than `.xl`): "the strip brings its own: `DayPrayerEntry` pads itself vertically". That no longer holds when a night is available:

- `NightTimesStrip` is now the last block, and it has no vertical padding of its own.
- The two night entries therefore sit `AppSpacing.md` from the card's bottom edge.
- The six markers above them get the extra inset from `DayPrayerEntry`.

I found this by reading the code, not by rendering it. Check it in the "City and night times" preview. Then either pad the night strip vertically or make the bottom padding depend on whether a night is shown, and update the comment.

**Fixed:** The night strip has its own vertical padding, and the card's bottom-margin comment describes both strips.

### Low: an unnamed map pick's reverse geocode is untested

The acceptance rule is "manual name, else reverse geocode, else absent". `resolvePlaceName()` implements it: `labelWithoutNetwork` returns `false` for a manual pick with no `name`, so the pick's coordinates are geocoded. The new test `manualCityNameIsAvailableWithoutGeocoding` covers the first branch, and existing tests cover the automatic geocode and the offline absence. But no test covers the middle case: a **manual pick with no name**, online, whose name should come from the geocoder.

This is also the one case where the card's city is in the device's language rather than the reader's choice. Add a test with `ManualPlace(name: nil)`, a stub resolver and `isOnline: true`.

**Fixed:** Added an online unnamed-manual-pick test that checks the resolved name and a single geocoder request.

### Low: the two new night tests depend on a fixture default

`aDayWithoutNightKeepsItsSixTimes` passes only because `PrayerTimeFixtures.schedule(on:)` builds its schedule with `night: nil`. Nothing in the test says so. If the fixture gains a night, the test still compiles but checks nothing about the missing-night state.

**Fix:** build the night-less schedule explicitly, as `theCardExposesTheDisplayedDaysNight` already does through `todaySchedule:`.

**Fixed:** The Home and Today no-night tests now construct schedules with `night: nil` explicitly.

## Criteria checked

| Acceptance item | Result |
|---|---|
| Hijri date | ✅ `HijriDateLabel.text(for: viewModel.hijriDate, …)` at the top of the headline. `hijriDate` is computed in `refresh()` in the place's zone (T17). It duplicates the header (see Low). |
| City: manual name, else reverse geocode, else absent | ✅ in code: `labelWithoutNetwork` (manual name, offline too), then `resolvePlaceName()` (geocode when online), and `nil` otherwise. The view also skips an empty string. It is drawn with `Text(verbatim:)`, which is right for a stored name. The middle branch for an unnamed pick is untested (see Low). |
| Night row | ✅ `NightTimesStrip`: middle of the night and last third, formatted by `l10n.timeString(_:in: state.timeZone)` so they are on the place's clock and in the chosen digits. It stacks vertically at accessibility sizes. It reads the ramp palette from the environment, as `DayPrayerStrip` does. Which night it shows after midnight is the Medium. |
| Night `nil` hidden | ✅ `if let night = viewModel.night`, with no placeholder. Tested (`aDayWithoutNightKeepsItsSixTimes`, with the caveat above). |
| Uncomputable day keeps `.unavailable` | ✅ `HomeView` still shows `StatusNotice(.prayerTimesUnavailable)`, and the existing failure test now also asserts `night == nil`. |
| AR digits + RTL previews | ✅ Three previews: Cairo with night; no night and no city; Arabic with `.arabicIndic` and `.rightToLeft`. |

Other checks:

- **Redraws:** the card's body reads `hijriDate`, `placeName`, `placeTimeCaptionName` and `night`. All four change only in `refresh()` or a name resolution, not on each tick, so the ticking stays inside `NextPrayerCountdown` and the rail, as the file's header comment requires.
- **Project rules:** no Domain file changed. Colours come through `theme` (the `onDayRamp` palette), type through `appFont`, and strings through `L10nKey`. The night labels reuse T7's `middleOfNightLabel` and `lastThirdOfNightLabel`. No `#if` was added.
- **Shared file:** T9 edits `NextPrayerCard` after T8, as the plan's sequencing requires. The card's `accessibilityHint` still uses `.prayerTimesSheetHint` ("Opens the full day's times"), which is T15's rename.
