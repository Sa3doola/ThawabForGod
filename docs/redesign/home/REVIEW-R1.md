# Home redesign R1 review

Reviewed `git show HEAD` for T1, T2, T3, T4, T15, and T16 against `PLAN.md`. One actionable finding:

## Finding

- **T3 · Medium — Arabic previews render in the host's layout direction.** `HomePreviewMatrix.variants` and `hero` inject an Arabic `LocalizationManager` but never set `layoutDirection` (`ThawabForGod/Features/Home/Views/Preview/HomePreviewMatrix.swift:102–130`). On iOS, `.localized(_:)` deliberately does not set that environment value (`Shared/Localization/UI/LocalizationEnvironment.swift:22–27`). Opening the Arabic preview from an English-hosted Xcode canvas therefore leaves Home and its hero left-to-right, so the required Arabic/RTL variants cannot verify mirroring. Set the direction explicitly at the preview root, as `HomeComponentPreview` already does, without changing the app's runtime localization behavior.

  **Fixed:** Both `variants` and `hero` now set preview-only layout direction from `language`. The iOS build was attempted on the installed iPhone 18 Pro simulator, but it is blocked by an unrelated compile error in the uncommitted `HomeFlowLayout.swift` (`HomeSpanKey` not found at line 66).
