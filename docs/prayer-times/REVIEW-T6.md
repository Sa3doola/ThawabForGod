# T6 review — month math and `DateRangeText`

Reviewed commit `1595b68` (`T1 + T6`), using `git log --oneline` and `git show 1595b68`. This review covers only its T6 files: `PrayerMonth.swift`, `GetPrayerMonthUseCase.swift`, `DateRangeText.swift`, and `PrayerMonthTests.swift`. The commit also contains T1 and unrelated project changes, which are outside this review.

## Findings

### High — toggling at the supported Hijri-year edges can produce a month that cannot load

`GetPrayerMonthUseCase.toggled` returns the Gregorian month containing its anchor without checking `isSupported` (lines 105–111). A Gregorian month is supported only when **both** its first and last days lie within Hijri years 1318…1500 (lines 116–131). In UTC, Muharram 1318 begins on 30 April 1900, so toggling that loadable Hijri month returns April, whose first 29 days are outside the supported range. Dhu al-Hijjah 1500 ends on 16 November 2077; toggling with today on that day returns November, whose last days are outside the range. In both cases `month()` rejects the returned kind (line 54). This contradicts the documented guarantee that toggling always lands on a reachable month and breaks the T6 edge-year criterion when T12 uses the result.

The edge test (`PrayerMonthTests.swift`, lines 291–307) says the Gregorian month holding the last supported Hijri day is reachable, but asserts only that its *next* month is unavailable. Add an assertion that the boundary Gregorian month itself loads, plus a toggle test from each boundary Hijri month, including offsets ±2. The supported-range policy needs to make those results consistent (for example, permit partial boundary Gregorian months with a defined rule for out-of-range rows, or keep the toggle on a loadable month).

### Medium — `DateRangeText` is not connected to the selected number system

Section 3.5 requires the range to build through `TimeFormattingService` for the chosen number system. `DateRangeText.string` instead accepts an arbitrary `(Int, Bool) -> String` closure (`DateRangeText.swift`, lines 42–72); its Gregorian and Hijri entry points pass that closure through. No T6 production caller supplies the app's formatting service or selected number system. The Arabic-Indic tests inject a standalone `NumberFormatter` (`PrayerMonthTests.swift`, lines 319–330), so they prove only that the formatter preserves digits supplied by a caller. They do not prove that a real Arabic-Indic preference reaches either header. Wire this explicitly in T12 and test both header forms with the app's selected number system; the year and isolate assertions already cover the formatter's output shape.

## Criteria checked

The T6 tests cover 29/30-day Hijri months, Hijri and Gregorian year rollover, leap February 2028, DST start and end in Gregorian months, a Hijri month across DST, offsets −2…+2 at a Hijri boundary, both-year header output, a `nil` polar schedule row, and Arabic-Indic digits with directional isolates in both range forms. The edge-year criterion is incomplete because the tests do not establish that the boundary months returned by toggle can load. No SwiftUI/UIKit import or hard-coded user-facing string was introduced in the T6 Domain files. No code was changed for this review.
