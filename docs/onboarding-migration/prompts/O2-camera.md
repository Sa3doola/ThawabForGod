# O2: camera (focus to any rect or corner)

Follow `_common.md`. Plan: §3.2, §3.3.

| Task | What |
|---|---|
| **O2.1** | Domain: `UnitRect` (four `Double`s), `OnboardingFocus` = `.none`, `.rect(UnitRect, padding:, spotlight:)`, `.corner(UnitPoint-like value, scale:)`, `.stops([Stop])` with `hold: Duration`. Pure function `OnboardingCameraMath.transform(for:in size:maxScale:) -> (scale, offset)`: `s = min(1/(w+2p), 1/(h+2p), maxScale)`, offset `(0.5 − centre) · size · s`, clamped so the screen edge never shows. |
| **O2.2** | Unit tests (Swift Testing): full rect = identity; each corner; tiny rect hits `maxScale`; clamp at all four edges; padding; RTL does **not** mirror screenshot coordinates. |
| **O2.3** | `OnboardingCamera` view modifier: applies scale + offset with `context.zoomAnimation`; `.stops` run through `keyframeAnimator` and restart when the page changes; **spotlight** = dim outside the rect (even-odd mask) + soft pulsing ring; Reduce Motion → `.none`, no pulse. Replaces the kit's `OnboardingZoom` everywhere; the iPad layout applies it inside the screen, iPhone/Mac to the whole device. |
| **O2.4** | DEBUG-only `OnboardingFocusEditor` and `OnboardingLaunchOptions` (pattern of `Features/Quran/Debug/QuranLaunchOptions.swift`): `-onboardingFocusEditor <screenshotName> -onboardingDevice phone|pad|mac` shows that screenshot in the right frame; drag a rect, the camera plays it, *Copy* puts the `.rect(UnitRect(x:…, y:…, w:…, h:…))` literal on the pasteboard (UIPasteboard / NSPasteboard). Strings here may use `Text(verbatim:)` (developer screen). |

Done when: tests green, the editor works on the iPhone simulator and Mac. Stop after O2.4.
