# O0 + O1: branch and kit port

Follow `docs/onboarding-migration/prompts/_common.md`. Plan: §0, §1, §3.1, K1–K7.

## O0: prep
1. Create branch `onboarding-migration` from the current branch.
2. Copy the kit's `Onboarding/` folder from the reference into `ThawabForGod/Features/Onboarding/_KitReference/` exactly as is, excluded from the build (rename files to `.swift.txt`). Commit `Onboarding O0: kit reference copy`. It is deleted at the end of O1.

## O1: port the kit into `Features/Onboarding/Kit` and `Layouts`
| Task | What |
|---|---|
| **O1.1** | `OnboardingConfiguration` (`@Entry`), `OnboardingContext`, `OnboardingFlow` (index, advance/back/skip, swipe, arrow keys, haptics, Reduce Motion, finish-once). Generic over a page type so later milestones plug in `OnboardingPage`. |
| **O1.2** | Components: `OnboardingDeviceFrame<Screen>` (iPhone, iPad), `MacBookFrame` (no `ConcentricRectangle`), `OnboardingScreenshotPager`, `OnboardingTextPager`, `OnboardingPageIndicator`, buttons via one `OnboardingButtonStyle` (glass on 26+, bordered fallback), and the new **phase rail** (three segments: Settings · Permissions · Features). Fix K1, K2 (add colour sets `DeviceBezel`, `DeviceBezelEdge`, `MacAluminum` through `AppColor`), K3, K6 (pager offsets flip in RTL). |
| **O1.3** | Layouts: `OnboardingPhoneLayout`, `OnboardingPadLayout` (landscape side-by-side, portrait stacked, blurred backdrop), `OnboardingMacLayout`. Choose layout by `horizontalSizeClass`, content by idiom (K5). Mac window scene is **not** added yet (O7). |
| **O1.4** | Previews only, with the kit's mock screenshots copied into `Resources/Assets.xcassets/Onboarding/Preview/`: each layout in ar + en, light + dark, and Reduce Motion. Delete `_KitReference/`. The app's current onboarding stays wired and unchanged. |

Done when: both builds are clean, the previews render in all variants, and `rules-checker` passes. Stop after O1.4.
