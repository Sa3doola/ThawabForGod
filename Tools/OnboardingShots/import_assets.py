#!/usr/bin/env python3
"""Imports onboarding's raw screenshots into the asset catalog (plan §4, O5.4).

Reads   Screenshots/onboarding/raw/<device>/<lang>/<appearance>/<name>.png   (from run.sh)
Writes  ThawabForGod/Resources/Assets.xcassets/Onboarding/<name>.imageset

One imageset per screen, with a variant per idiom (iphone, ipad, mac) × locale (ar, en) ×
luminosity (any, dark), so a page names one screenshot and the asset catalog picks the right
device, language and appearance. App thinning ships only the device's idiom.

Each image is resized with `sips` (phone 50%, pad 40%, mac 50% — the frames draw them far
smaller than captured) and encoded as JPEG at quality 80. Prints a size report per idiom and exits
non-zero if any idiom is over the 8 MB budget.

    python3 -I Tools/OnboardingShots/import_assets.py
    python3 -I Tools/OnboardingShots/import_assets.py --remove-preview   # also delete the O1 mocks

Standard library and `sips` only.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RAW = os.path.join(ROOT, "Screenshots", "onboarding", "raw")
CATALOG = os.path.join(ROOT, "ThawabForGod", "Resources", "Assets.xcassets", "Onboarding")
PREVIEW = os.path.join(CATALOG, "Preview")

SCALE = {"phone": 0.5, "pad": 0.4, "mac": 0.5}
IDIOM = {"phone": "iphone", "pad": "ipad", "mac": "mac"}
JPEG_QUALITY = "80"
BUDGET_BYTES = 8 * 1024 * 1024


def pixel_width(path):
    out = subprocess.run(["sips", "-g", "pixelWidth", path], capture_output=True, text=True, check=True).stdout
    return int(out.strip().split()[-1])


def encode(source, destination, scale):
    width = max(1, round(pixel_width(source) * scale))
    subprocess.run(
        ["sips", "-s", "format", "jpeg", "-s", "formatOptions", JPEG_QUALITY,
         "--resampleWidth", str(width), source, "--out", destination],
        capture_output=True, check=True,
    )


def collect():
    """{name: [(device, lang, appearance, path)]} from the raw tree."""
    shots = {}
    if not os.path.isdir(RAW):
        return shots
    for device in sorted(os.listdir(RAW)):
        if device not in SCALE:
            continue
        for lang in sorted(os.listdir(os.path.join(RAW, device))):
            for appearance in sorted(os.listdir(os.path.join(RAW, device, lang))):
                folder = os.path.join(RAW, device, lang, appearance)
                if not os.path.isdir(folder):
                    continue
                for file in sorted(os.listdir(folder)):
                    if file.endswith(".png"):
                        name = file[:-4]
                        shots.setdefault(name, []).append((device, lang, appearance, os.path.join(folder, file)))
    return shots


def write_imageset(name, variants, sizes):
    imageset = os.path.join(CATALOG, f"{name}.imageset")
    # Rebuilt whole, so a variant dropped from the raw tree does not linger.
    if os.path.isdir(imageset):
        shutil.rmtree(imageset)
    os.makedirs(imageset)

    images = []
    for device, lang, appearance, source in variants:
        filename = f"{name}-{device}-{lang}-{appearance}.jpg"
        destination = os.path.join(imageset, filename)
        encode(source, destination, SCALE[device])
        sizes[device] = sizes.get(device, 0) + os.path.getsize(destination)

        entry = {"filename": filename, "idiom": IDIOM[device], "locale": lang}
        if appearance == "dark":
            entry["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
        images.append(entry)

    contents = {
        "images": images,
        "info": {"author": "xcode", "version": 1},
        "properties": {"localizable": True},
    }
    with open(os.path.join(imageset, "Contents.json"), "w") as handle:
        json.dump(contents, handle, indent=2)
        handle.write("\n")


def main():
    shots = collect()
    if not shots:
        print(f"No raw screenshots under {RAW}. Run Tools/OnboardingShots/run.sh first.", file=sys.stderr)
        return 1

    os.makedirs(CATALOG, exist_ok=True)
    namespace = os.path.join(CATALOG, "Contents.json")
    if not os.path.exists(namespace):
        with open(namespace, "w") as handle:
            json.dump({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}}, handle, indent=2)

    sizes = {}
    for name, variants in sorted(shots.items()):
        write_imageset(name, variants, sizes)
        print(f"  {name}: {len(variants)} variants")

    if "--remove-preview" in sys.argv and os.path.isdir(PREVIEW):
        shutil.rmtree(PREVIEW)
        print("Removed the O1 preview mocks (Onboarding/Preview).")

    print("\nSize per idiom (what app thinning ships to one device):")
    over = False
    for device in ("phone", "pad", "mac"):
        size = sizes.get(device, 0)
        flag = "  OVER BUDGET" if size > BUDGET_BYTES else ""
        over = over or size > BUDGET_BYTES
        print(f"  {IDIOM[device]:6} {size / 1024 / 1024:6.2f} MB{flag}")

    if over:
        print(f"\nOver the {BUDGET_BYTES // 1024 // 1024} MB budget for at least one idiom.", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
