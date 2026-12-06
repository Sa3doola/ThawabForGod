# Noor — Prayer Times Update: Requirements + Claude ⇄ Codex Workflow

Put this file in the repo at `docs/prayer-times/REQUIREMENTS.md` (sections 1–2),
and keep the prompts (section 4) handy. Both models read the same files, so
nobody re-explores from scratch.

---

## 1. Requirements

### R1 — Home card (Prayer Times)
- Current Hijri date
- Current location city name
- Next prayer name + live countdown timer under it
- All prayer times (Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha)
- Midnight + last third of the night under them
- Tap → **push navigation** (NavigationStack, not sheet) to Today screen (R2)

### R2 — Today Prayer Times screen
- Today's Gregorian date + Hijri date
- City name
- List of prayer times + midnight + last third of night
- Toolbar: **Settings** (R3) and **Calendar** (R4)

### R3 — Prayer Settings screen
1. **Location**
   - Online + location permission → pick from map
   - Offline OR permission denied → pick from bundled `OfflineCity` list
   - Show current location permission status (enabled / disabled)
2. **Calculation**: `PrayerCalculationMethod` + Asr method (Shafi / Hanafi)
3. **Per-prayer adjustment**: +/- 1 minute steps per prayer
4. **Notifications**
   - Show permission status
   - Denied → button opens system Settings
   - Authorized → toggle per prayer for reminders
5. **Presentation + draft / apply model**
   - Settings is **presented** (sheet) from the Today screen toolbar.
   - All edits are a draft. Nothing applies until **Done** or **Restore**.
   - **Done** → apply the draft: recompute times, refresh Home card, reload
     widgets (WidgetCenter), reschedule all pending prayer notifications.
   - **Restore** → reset ALL settings to defaults, then apply the same way.
   - **Dismiss** action (or swipe-down) → discard the draft, nothing changes.

### R3.1 — Notification scheduling
- Schedule reminders **one week ahead** (7 days × 5 prayers = 35 requests,
  under the iOS 64 pending limit).
- Scheduled local notifications fire even if the app is never opened.
- **Primary refresh = background task** (`BGAppRefreshTask`): runs without
  the user opening the app and schedules the next 7 days.
- Backup only: also refill on app launch and after Done / Restore, in case
  iOS skipped the background run (Background App Refresh off, Low Power
  Mode, app force-quit).
- Only enabled prayers (per-prayer toggles) get scheduled.

### R4 — Monthly Calendar screen
- Full month of prayer times (one row per day)
- Next / previous month
- Toggle: Hijri month ⇄ Gregorian month
- Header shows the range in the *other* calendar
  (Hijri month shown → Gregorian start–end dates; and vice versa)

### R5 — Remove Prayer Tracker
- Delete the feature, its views, view models, persistence, DI wiring,
  routes, Home entry points, localized strings, and tests.
- Handle any stored tracker data (migration / cleanup) so the app doesn't crash.

## 2. Open questions (Claude answers these in the plan, Codex checks them)
- Decided: Restore = reset to defaults; Dismiss = discard draft.
- Decided: notifications scheduled 7 days ahead + weekly background refresh.
- Midnight / last third: use Adhan `SunnahTimes` (middleOfTheNight,
  lastThirdOfTheNight) — confirm it's already available in the project.
- Adjustments: Adhan `PrayerAdjustments` — store per prayer in settings.
- Widget: does it read from a shared App Group store? Settings must be
  written there so the widget matches.
- Is `BGTaskScheduler` already set up (Info.plist permitted identifiers,
  Background Modes → Background fetch)? If not, list it as a task.

---

## 3. Workflow

| Step | Who | Output |
|---|---|---|
| 0 | You | Branch `feature/prayer-times-v2`, add `docs/prayer-times/REQUIREMENTS.md`, add `AGENTS.md` (Codex reads this; just point it to `CLAUDE.md`) |
| 1 | **Claude** | Explore + write `docs/prayer-times/PLAN.md` |
| 2 | **Codex** | Review → `docs/prayer-times/REVIEW.md` (no code) |
| 3 | **Claude** | Fix plan from review → PLAN.md final, tasks tagged `[Claude]` / `[Codex]` |
| 4 | Both | Implement one task per fresh session |
| 5 | Cross-review | Codex reviews Claude's tasks; Claude reviews Codex's |

**Task split rule (saves tokens):**
- **Claude** → logic-heavy, cross-cutting: settings draft/apply pipeline,
  notification rescheduling, widget sync, calendar Hijri⇄Gregorian month math,
  location online/offline switching.
- **Codex** → well-specified, mechanical: remove Prayer Tracker, SwiftUI views
  from the plan, localization strings (AR/EN), unit tests, navigation wiring.

**Token savers:**
- PLAN.md lists exact files per task → no re-exploring.
- New session per task; prompt = "Do task T# from PLAN.md".
- Each task ends with build passing + a checkbox ticked in PLAN.md.
- Reviews only see the diff: `git diff main...HEAD -- <files>`.

---

## 4. Prompts (copy-paste)

### Step 1 — Claude Code (Opus 5.5): explore + plan
```
Read CLAUDE.md and docs/prayer-times/REQUIREMENTS.md.

Explore the codebase for everything related to: prayer times engine (Adhan),
Home prayer card, prayer settings, location (CoreLocation, OfflineCity,
reverse geocoding), notifications, widgets (App Group / shared store),
Hijri calendar code, navigation/coordinators, and the Prayer Tracker feature.

Do NOT write code. Write docs/prayer-times/PLAN.md with:
1. Current state: each relevant file, what it does, what must change (table).
2. Answers to the open questions in REQUIREMENTS.md section 2.
3. Target design: new/changed types per layer (Domain / Data / Features),
   the PrayerSettings draft→apply flow, and what "apply" triggers
   (recompute, Home refresh, WidgetCenter reload, notification reschedule).
4. Prayer Tracker removal checklist (files, DI, routes, strings, stored data).
5. Tasks T1..Tn, small and independent where possible. For each:
   owner [Claude] or [Codex], files touched, acceptance criteria,
   dependencies. Put removal + pure-UI + tests on Codex; logic/infra on Claude.
6. Risks and test plan.
Keep it concise. Use tables.
```

### Step 2 — Codex: review the plan
```
Read AGENTS.md, CLAUDE.md, docs/prayer-times/REQUIREMENTS.md and
docs/prayer-times/PLAN.md. Verify the plan against the actual code
(open the files it cites).

Do NOT write code. Write docs/prayer-times/REVIEW.md listing:
- Requirements missed or misread
- Wrong file/type references (things that don't exist or are named differently)
- Missing edge cases (offline, permission denied, DST, high latitudes,
  64-notification limit, month boundaries, RTL/Arabic digits, widget sync)
- Tasks that are too big, wrongly ordered, or wrongly assigned
Each item: severity (High/Med/Low), plan section, suggested fix. Be brief.
```

### Step 3 — Claude: finalize
```
Read docs/prayer-times/REVIEW.md. Update PLAN.md: accept or reject each item
with a one-line reason (add a "Review resolution" section). Then mark PLAN.md
status: FINAL.
```

### Step 4 — Implementation (each model, fresh session per task)
```
Read CLAUDE.md (or AGENTS.md) and docs/prayer-times/PLAN.md.
Implement task T<#> only. Touch only the files it lists unless required —
if so, note it. Build with xcodebuild; fix all errors/warnings; add/update
tests listed in the task. Tick T<#> in PLAN.md and add a 2-line summary under it.
Don't commit.
```

### Step 5 — Cross-review
```
Review task T<#> against PLAN.md acceptance criteria.
Run: git diff -- <files from T#>
Report bugs, missed criteria, and CLAUDE.md convention violations. No rewrites.
```
