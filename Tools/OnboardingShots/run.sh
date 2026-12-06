#!/bin/zsh
#
# Captures onboarding's screenshots (plan §4, O5.3): iPhone, iPad and Mac × Arabic and English ×
# light and dark, by running OnboardingScreenshotTests in -screenshotMode. Raw PNGs land in
# Screenshots/onboarding/raw/<device>/<lang>/<appearance>/<name>.png (git-ignored); then run
# import_assets.py.
#
#   Tools/OnboardingShots/run.sh                  # everything
#   Tools/OnboardingShots/run.sh phone ar dark    # one device, one language, one appearance
#   Tools/OnboardingShots/run.sh pad all light
#
# Simulators default to the plan's devices; override with PHONE_SIM / PAD_SIM when this Mac has
# others, e.g. PHONE_SIM="iPhone 18 Pro".
set -euo pipefail

ROOT=${0:A:h:h:h}
OUT="$ROOT/Screenshots/onboarding/raw"
PHONE_SIM=${PHONE_SIM:-"iPhone 17 Pro"}
PAD_SIM=${PAD_SIM:-"iPad Pro 13-inch (M5)"}

devices=(${1:-all}); [[ $devices == all ]] && devices=(phone pad mac)
languages=(${2:-all}); [[ $languages == all ]] && languages=(ar en)
appearances=(${3:-all}); [[ $appearances == all ]] && appearances=(light dark)

project=(-scheme ThawabForGod -project "$ROOT/ThawabForGod.xcodeproj")
only=(-only-testing:ThawabForGodUITests/OnboardingScreenshotTests)

udid_for() {
  xcrun simctl list devices available | grep -F "    $1 (" | head -1 | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}' || true
}

mkdir -p "$OUT"
for device in $devices; do
  if [[ $device == mac ]]; then
    destination="platform=macOS"
  else
    name=$([[ $device == phone ]] && echo "$PHONE_SIM" || echo "$PAD_SIM")
    udid=$(udid_for "$name")
    if [[ -z $udid ]]; then
      echo "No simulator named '$name' — set ${(U)device}_SIM. Skipping $device." >&2
      continue
    fi
    xcrun simctl boot "$udid" 2>/dev/null || true
    xcrun simctl bootstatus "$udid" -b >/dev/null
    xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 \
      --cellularMode active --cellularBars 4 --wifiBars 3
    destination="platform=iOS Simulator,id=$udid"
  fi

  echo "== $device: building for testing"
  xcodebuild build-for-testing $project -destination "$destination" -quiet

  for lang in $languages; do
    for appearance in $appearances; do
      echo "== $device $lang $appearance"
      [[ $device != mac ]] && xcrun simctl ui "$udid" appearance "$appearance"
      TEST_RUNNER_ONBOARDING_SCREENSHOT_DIR="$OUT" \
      TEST_RUNNER_ONBOARDING_LANG="$lang" \
      TEST_RUNNER_ONBOARDING_APPEARANCE="$appearance" \
        xcodebuild test-without-building $project -destination "$destination" $only -quiet || \
        echo "!! some captures failed for $device $lang $appearance — see the xcresult" >&2
    done
  done

  [[ $device != mac ]] && xcrun simctl status_bar "$udid" clear
done

echo "Raw screenshots: $OUT"
echo "Next: python3 -I $ROOT/Tools/OnboardingShots/import_assets.py"
