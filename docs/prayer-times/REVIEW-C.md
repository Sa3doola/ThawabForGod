# Prayer Times v2: Review C

Reviewed the task commits recorded in `docs/prayer-times/STATUS.md`: T5 (`1f3c7c3`), T11 (`9770ffc`), and T17 (`b5e8554`), against their acceptance criteria in `PLAN.md`.

## Findings

### T11 — Medium: macOS map mode cannot load tiles or resolve map picks

`LocationPickerViewModel.mode` selects `.map` whenever authorization is granted and reachability reports online (`ThawabForGod/Features/PrayerTimes/LocationPickerViewModel.swift:35`). The macOS app is sandboxed, but `ThawabForGod/ThawabForGod.entitlements` contains only the app group and grants no outgoing network access. The network monitor can therefore report online while MapKit tile requests and the reverse geocoder are blocked by the sandbox. A map pick may remain without the required place name and time zone, falling back to the device zone. This fails T11's Mac map verification and map-pick resolution criteria; PLAN §5.0 already records Risk 12 as open.

## No findings

- **T5:** The reviewed planner and notification service enforce the seven-day prayer window plus notice, filter to enabled obligatory prayers, preserve unrelated pending identifiers, and place the window-ending notice after the last planned reminder. The on-device background launch check remains unverified per STATUS, but I found no code defect in the reviewed acceptance-critical paths.
- **T17:** Place-zone calculations are carried through schedules, day rollover, widget timelines, reminder planning, formatting, and reminder presentation. The reviewed tests cover the Cairo-on-London scenario and automatic-mode fallback; I found no concrete behavior defect against the acceptance criteria.
