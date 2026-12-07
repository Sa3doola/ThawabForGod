# T10 review: Prayer Settings sheet and Today's Settings button

I read T10 with `git show f3818af` (`WIP: T10 + T8 review + T8 fixes`). The commit bundles T10 with the T8 review fixes. These findings cover only T10's files:

- `PrayerSettingsSheet.swift` (new)
- `HomeCoordinator` (`isShowingPrayerSettings`) and `HomeCoordinatorView` (the sheet)
- the Settings toolbar item in `TodayPrayerTimesView`
- `AppContainer.makeLocationPickerViewModel(settings:)` and the `AppSectionView` wiring
- the new test in `PrayerSettingsWiringTests`

I read the files as they are at `f3818af`, not the working tree, which has uncommitted Home changes. I changed no code.

**Verdict:** T10 is ticked in PLAN, but one acceptance item is not met. **Restore cannot be reached**, so the task is not done. Apart from that, the sheet matches §3.2. At `f3818af` the iOS and macOS builds are clean and all 1,495 unit tests pass (STATUS.md). That answers the PLAN note, which says only "focused tests" were run.

**Post-fix verdict:** All findings below have been addressed in the working tree. The focused tests and iOS/macOS builds pass. The original verdict and line references above describe `f3818af`.

## Findings

### High: no control opens Restore

The sheet declares `isConfirmingRestore` (`PrayerSettingsSheet.swift:34`) and attaches a `confirmationDialog` to it (lines 73–81). The dialog's destructive button calls `apply(restore: true)`. But nothing sets `isConfirmingRestore` to `true`:

- the toolbar has only Cancel and Done (lines 50–62);
- none of the four sections has a Restore row.

`git grep isConfirmingRestore` finds only the declaration and the binding. The `prayerSettingsRestore` key appears only as the dialog's button title.

So Restore, the confirmation and D1's reset all exist, but a reader can't reach any of them. The acceptance item "Done / Restore (confirm) / Dismiss" is two-thirds met. Nothing caught this:

- none of the three previews would show a missing button;
- the wiring test doesn't touch Restore;
- T14's smoke flow covers Done only.

**Fix:** add a Restore control that sets `isConfirmingRestore = true`. Either a destructive button in its own section at the foot of the form, or a toolbar item. Disable it while `isApplying`. Then add Restore to T14's flow or to the manual checklist.

**Fixed:** A destructive Restore button now sits in its own section at the form's foot, is disabled during apply, and opens the confirmation dialog through the view model. T14's manual check should include confirming and cancelling Restore.

### Medium: Done holds the sheet open until reminders and widgets are rebuilt

`apply(restore:)` runs `await viewModel.done()` (or `restore()`) and only then calls `dismiss()` (lines 213–220). `done()` awaits `ApplyPrayerSettingsUseCase.apply`, which awaits `refresher.refresh()`. That call is `await loop.value` on the refresher's drain loop (`PrayerTimesRefresher.swift`). So the sheet stays up until all of this has finished:

- the 35 + 1 notification requests have been rescheduled, each with its artwork copied;
- the widgets have reloaded;
- the next BG task has been booked.

The wait can cover more than one run:

- The loop doesn't end while requests are pending.
- The same apply changes `RootView.legacySettingsKey`, whose `onChange` queues a second `refresh()` into that loop (REVIEW-T4 Medium 2, still open until T13).
- A Done made during a foreground or BG run waits for that run too.

During all of this, Done and Cancel are disabled and `interactiveDismissDisabled(true)` is set. Nothing shows progress. The sheet looks frozen, and it has no way out if a run stalls.

This also contradicts `PrayerSettingsViewModel.done()`'s own doc comment: "The view dismisses as soon as this is called; the write happens before the first suspension." The design in §3.3 makes that safe: steps 1–3 run synchronously before the first `await`.

**Fix:** dismiss right after starting the apply, and let the refresh finish in the background. For example, start `Task { await viewModel.done() }` and call `dismiss()` without awaiting it. Steps 1–3 will already have run by the time the sheet goes. If the sheet should wait, add a progress state, and at least re-enable Cancel.

**Fixed:** The view model commits steps 1–3 synchronously, starts a separate refresh task for steps 4–6, and the sheet dismisses immediately after that task starts.

### Low: the location row shows an action label as its value

`locationName` (lines 102–107) needs a name for the current place:

- **Automatic:** it shows `.useCurrentLocation` ("Use Current Location"), which is a button label, not a description.
- **Manual pick with no name:** it shows `.pickOnMap` ("Pick on Map"), another action, which reads as if nothing were chosen yet.

The row's label is also `.prayerSettingsLocationSection`, the same word as the section header above it, so "Location" appears twice.

**Fix:** a value string for automatic, for example "Current location" (`locationPermissionOn`'s wording, or a new key in T15). For an unnamed pick, show the coordinates or a "Pinned location" string.

**Fixed:** New Arabic and English keys provide “Current location,” “Pinned location,” and a distinct “Place” row label.

### Low: `previewSchedule` is computed five times per redraw

`previewSchedule` is a computed property that calls `todaysSchedule(draft)`, which runs a full Adhan calculation (`PrayerSettingsViewModel.swift:35`). `adjustmentSection` reads it once per row inside `ForEach` (line 130). So every body evaluation runs five calculations, and every stepper tap causes one. Each is cheap, but the result is identical for all five rows.

**Fix:** read it once into a local in `adjustmentSection` and pass each row its time.

**Fixed:** `adjustmentSection` reads the draft schedule once and shares it across the five rows.

### Low: deep links don't close the sheet

`isShowingPrayerSettings` lives on the coordinator, but no deep link clears it. Two cases follow, which I found by reading the code and haven't reproduced:

- **`.prayerTimes` link:** `AppContainer+DeepLink` pops and pushes Today underneath an open sheet.
- **Link to another section:** with the split view's `.id(selectedTab)`, `HomeCoordinatorView` is rebuilt. The sheet goes, and its draft is dropped by `onDisappear`, but the flag stays `true`. Returning to Home could then present the sheet again unasked.

**Fix:** decide what a deep link does to an open sheet. Either leave it up and document that, or clear the flag in `open(_ link:)`. Note it on the T14 manual checklist.

**Fixed:** `open(_ link:)` clears the sheet flag before routing; a routing test covers Today, Quran, and Home links.

### Low: nothing tests the sheet's own logic

The one new test (`sheetLocationPickerEditsTheSameDraftWithoutWritingUntilDone`) proves the picker and the sheet share a draft. The rest of the sheet's logic is covered only by reading the code:

- the "no change → dismiss without applying" shortcut;
- Restore going through the dialog;
- `revalidate()` on `scenePhase == .active`;
- the notification row switching between its three states.

The View-level parts are hard to unit-test, and the acceptance asks only for previews. But the High above shows what that costs. Moving the shortcut and the Restore flow into the view model (for example, `requestDone() -> Bool`) would make both testable.

**Fixed:** The view model owns the no-change Done shortcut, Restore confirmation state, and confirmed reset. Tests cover no-op Done, synchronous commit before dismissal, cancelled confirmation, and confirmed Restore.

## Note (not a T10 defect)

The sheet's only route back to **automatic** is the picker. In list mode, `OfflineCityList` shows "Use Current Location" only when authorization is `.notDetermined` (lines 34–40). So with access **authorized but offline**, a manual draft can't be switched back to automatic, even though GPS needs no network. §3.2 literally gives the list "otherwise", so this is a plan gap in T11's view, not something T10 introduced. It shows up through T10's sheet. Possible fixes: offer "Use Current Location" in the list whenever authorization is `.authorized`, or put an Automatic/Manual choice in the sheet itself.

**Fixed:** The offline list offers “Use Current Location” when access is authorized and keeps the request action for undetermined access. A draft-only test covers the authorized-offline path.

## Criteria checked

| Acceptance item | Result |
|---|---|
| 4 sections bound to the T4 VM | ✅ Location, Calculation, Adjustments and Notifications. Each binding reads `viewModel.draft` and writes through the VM's draft-only setters. The picker gets the same `PrayerSettingsViewModel` (`makeLocationPickerViewModel(settings:)`), which the new wiring test checks. |
| Done | ✅ With no changes it dismisses and writes nothing; otherwise it commits before dismissal and the refresh completes independently (see Medium). |
| Restore (confirm) | ✅ Fixed above; the destructive button opens the dialog. |
| Dismiss | ✅ Cancel and swipe both drop the draft (`viewModel.dismiss()` in Cancel and in `onDisappear`). Nothing is written. |
| ±1 steppers showing adjusted time (AR digits) | ✅ `Stepper(step: 1)` over `PrayerTimeAdjustments.range` (±30), for the five obligatory prayers only, so not Sunrise. The adjusted time comes from the draft's `previewSchedule`, formatted by `l10n.timeString(_:in:)` in the draft place's zone. The Arabic preview selects `.arabicIndic`. |
| Permission rows per §3.2 | ✅ Notifications: `authorized` shows the 5 toggles, `notDetermined` shows "Allow", `denied` shows "Open Settings" (iOS `openNotificationSettingsURLString`; Mac the Notifications pane URL). Location: status always, plus the denied-automatic warning. The map-or-list choice is in the pushed T11 picker. Revalidation runs on appear and on `scenePhase == .active`. Lost notification access hides the toggles but keeps their draft values. |
| Previews per permission state | ✅ Three previews cover all three cases of both `LocationAuthorization` and `NotificationAuthorization`; the denied one is in Arabic with Arabic-Indic digits. |
| Mac sheet sized | ✅ `#if os(macOS)` frame of 480–560 × 550–680, a little larger than the old `PrayerTimesSheet`'s 420–520 × 400–640. |
| Today's Settings button | ✅ A `.primaryAction` toolbar item on Today sets `coordinator.isShowingPrayerSettings`. The sheet is attached to `HomeCoordinatorView`, and there is no `.inspector` in the detail column. |

Project rules:

- **Imports and state:** no Domain file was added, and no SwiftUI/UIKit import reached Domain. State uses `@Observable` and `@State`.
- **Colours and strings:** colours come from `theme`. Every user-facing string is an `L10nKey`; the Mac Settings URL is not user-facing.
- **Navigation:** the in-sheet `NavigationLink { … }` pushes onto the sheet's own stack rather than a section stack, so the rule against `NavigationLink(value:)` doesn't apply.
- **Shared files:** `AppContainer` gained only its own factory.
