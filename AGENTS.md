# AGENTS.md — Noor

Instructions for Codex (and any non-Claude agent) working in this repo.

## Project rules
`CLAUDE.md` is the source of truth for architecture, conventions, build
commands, and don'ts. Read it fully before any work and follow it exactly.
If this file and `CLAUDE.md` ever disagree, `CLAUDE.md` wins.

## Current work: Prayer Times v2
- Requirements: `docs/prayer-times/REQUIREMENTS.md`
- Plan: `docs/prayer-times/PLAN.md` (written by Claude)
- Your review goes in: `docs/prayer-times/REVIEW.md`

## How to work here
- Do only the task you were given (e.g. "T4 from PLAN.md"). Don't refactor or
  touch files outside that task unless required — if you must, note why.
- Planning / review tasks: write the requested doc only. No code changes.
- Implementation tasks:
  1. Read the task's files and acceptance criteria in `PLAN.md`.
  2. Implement, then build with the `xcodebuild` command in `CLAUDE.md`.
  3. Fix all errors and warnings. Add/update the tests the task lists.
  4. Tick the task's checkbox in `PLAN.md` and add a 2-line summary under it.
  5. Don't commit, push, or change branches.
- Reviews: review only the diff for the given task
  (`git diff -- <files>`). Report issues; don't rewrite the code.

## Hard rules
- Swift 6 strict concurrency; `@Observable` ViewModels; no Combine,
  no `ObservableObject`, no singletons for app logic.
- Domain layer: pure Swift, no SwiftUI/UIKit imports.
- Never hand-edit `project.pbxproj`, signing, or entitlements.
- No hardcoded user-facing strings — Arabic + English in String Catalogs, RTL-safe.
- Don't invent APIs. If unsure a symbol exists, check or say so.
- Don't add dependencies without being asked.
