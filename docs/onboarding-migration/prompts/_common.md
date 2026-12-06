<!-- Included by reference in every prompt below. -->
## Rules for every onboarding session
- Read `CLAUDE.md` and `ONBOARDING_MIGRATION_PLAN.md` first. The plan's §1 decisions are locked; don't reopen them.
- Invoke `swiftui-expert:swiftui-expert-skill` before SwiftUI work and `swift-concurrency:swift-concurrency` before async/isolation work.
- Targets iOS 17 / macOS 15: any newer API (glass styles, `ConcentricRectangle`) only behind `if #available`, with a fallback.
- No literal colours or fonts in views (`@Environment(\.theme)`, `.appFont`), no hard-coded strings (`L10nKey`, ar + en together), numbers through `LocalizationManager`, preferences only through `SettingsStore`, and **only write a key the user actually chose**.
- Domain is pure Swift (no SwiftUI). Constructor injection, wired in `AppContainer`. `@Observable`, no `ObservableObject`.
- Don't hand-edit `project.pbxproj`; new files in the right folder are picked up automatically.
- Read-only reference: `~/Desktop/Work/iOS Career/AnimationOnboarding`. Never modify it.
- Branch `onboarding-migration`. One commit per task: `Onboarding Ox.y: …`.
- Every task builds clean (warnings = failures) on `platform=iOS Simulator,name=iPhone 17` **and** `platform=macOS`; unit tests for the touched code pass (`-skip-testing:ThawabForGodUITests` while iterating).
- Subagents from `.claude/agents/` with their own `model:` (never pass a model override): `feature-implementer` writes, `l10n-porter` does the Arabic/English strings, `ui-test-writer` writes UI tests, `rules-checker` checks every commit against `CLAUDE.md`. You (main) build, test and commit.
- **Stop report (short):** per task the commit hash and one line; decisions for Saad with your recommendation; new Arabic strings to review; one manual checklist grouped by device (iPhone, iPad, Mac).
