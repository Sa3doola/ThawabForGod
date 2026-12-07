# Onboarding screenshots

The Permissions and Features pages show real screens of the app inside the device frames. They're
generated, never hand-made (plan D9, §4): a UI test captures each screen in a fixed state, and a
script imports them into the asset catalog.

## The fixed state

`-screenshotMode YES` (DEBUG only, `OnboardingScreenshotMode`) launches the app on in-memory data,
so the simulator's real install is untouched:

- **Friday 6 March 2026, 09:41**, which the app's own Umm al-Qura calendar gives as **17 Ramadan 1447**
  (`OnboardingScreenshotModeTests` pins this);
- **Makkah**, with Umm al-Qura and the Shafi'i madhab, and the app's clock in `Asia/Riyadh`;
- two bookmarks, a reading position on page 50, recent activity, three prayers logged;
- every reminder on, onboarding done, every tip hidden;
- `-appearance light|dark` for this launch only.

Screens are reached with `-onboardingOpen noor://…`, `-onboardingSettingsRoute prayerTimes` and the
Quran's own launch options.

## Run it

```bash
# 1. Capture (boots the simulators, overrides the status bar to 9:41, sets light/dark):
Tools/OnboardingShots/run.sh                       # iPhone, iPad, Mac × ar, en × light, dark
Tools/OnboardingShots/run.sh phone ar dark         # one combination
PHONE_SIM="iPhone 18 Pro" PAD_SIM="iPad Pro 13-inch (M4)" Tools/OnboardingShots/run.sh
                                                   # if this Mac lacks the plan's simulators

# 2. Import (resizes, JPEG q80, one imageset per screen, size report, fails over 8 MB per idiom):
python3 -I Tools/OnboardingShots/import_assets.py
python3 -I Tools/OnboardingShots/import_assets.py --remove-preview   # once all pages use real shots
```

Raw PNGs go to `Screenshots/onboarding/raw/<device>/<lang>/<appearance>/<name>.png` (git-ignored).
Only `ThawabForGod/Resources/Assets.xcassets/Onboarding/<name>.imageset` is committed.

To re-run one screen, run the test by hand with the same variables run.sh sets:

```bash
TEST_RUNNER_ONBOARDING_SCREENSHOT_DIR="$PWD/Screenshots/onboarding/raw" \
TEST_RUNNER_ONBOARDING_LANG=ar TEST_RUNNER_ONBOARDING_APPEARANCE=dark \
xcodebuild test -scheme ThawabForGod -project ThawabForGod.xcodeproj \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:ThawabForGodUITests/OnboardingScreenshotTests/testHadith
```

## The screens

| Name | How it is reached | Used by |
|---|---|---|
| `home` | launch | Location, Welcome |
| `prayerTimes` | `noor://prayer-times` | Location (second camera stop) |
| `remindersSettings` | `-onboardingSettingsRoute prayerTimes`, then open the Prayer Settings sheet (iOS; the Mac's is by hand) | Notifications |
| `mushaf` | `-quranMode mushaf -quranPage 50` | Mushaf |
| `quranSeparated` | `-quranMode separated -quranSurah 2 -quranAyah 255 -quranPanel 2:255` | Quran |
| `hadith` | `noor://hadith` | Hadith |
| `calendarMoon` | `noor://calendar` | Islamic calendar & moon |
| `adhkar` | `noor://adhkar` | Adhkar |
| `menuBar` | the whole screen, Mac only | Open at login |

After importing, point the catalog at the new names: `NoorOnboardingCatalog.screenshot(_:on:)`
still returns the O1 mocks (`Preview/<device>-<name>`). Return the bare name instead, rename the
rows' screenshots to the table above, and re-aim each page's focus with the focus editor
(`-onboardingFocusEditor <name>`). Re-run whenever a screen in this table changes.

**The `mushaf` and Quran shots show the printed Madani page only in a build with the full (QUL) data.**
Those images are QUL-derived and must not be committed until the requests in
`docs/release/license-requests.md` are answered. Capture from a public (Tanzil) build if they are to be
committed now.
