# Onboarding migration prompts

Paste one file per Claude Code session, in order. Each session runs on **Opus** (`/model opus`), starts fresh, and stops for review. The plan is `ONBOARDING_MIGRATION_PLAN.md` (repo root); every prompt relies on it.

| Order | File | Milestone |
|---|---|---|
| 1 | `O0-O1-kit-port.md` | Branch + port the AnimationOnboarding kit |
| 2 | `O2-camera.md` | Camera: focus to any rect/corner, stops, spotlight, editor |
| 3 | `O3-domain-flow.md` | Phases, catalog, draft, cities, version/resume, router |
| 4 | `O4-settings-phase.md` | Phase ① Settings with live previews |
| 5 | `O5-screenshots.md` | Screenshot test + scripts + asset import |
| 6 | `O6-permissions-phase.md` | Phase ② Permissions |
| 7 | `O7-features-phase.md` | Phase ③ Features + live widgets + Mac floating window |
| 8 | `O8-ready-cleanup.md` | Ready hand-off, replay/What's New, cleanup, docs |

After O5, run `Tools/OnboardingShots/run.sh` on your Mac yourself (simulators + Mac app), then continue with O6.
