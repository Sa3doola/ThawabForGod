#!/usr/bin/env python3
"""Build the bundled offline city list.

Writes `ThawabForGod/Resources/Cities/offline-cities.json`: the cities a reader
can pick when the device will not, or cannot, say where it is (no permission, no
network for a map). Read by `BundledOfflineCityRepository`.

Source: GeoNames (https://www.geonames.org), CC BY 4.0, credited in Settings →
Sources. Three downloads, cached under `.cache/` (git-ignored):

- `cities15000.zip`: every place of 15,000 people or more: name, coordinates,
  country, population, IANA time zone, and whether it is a capital (`PPLC`).
- `alternatenames/<CC>.zip`, one per country that has a selected city: the
  English and Arabic names.

Which cities: `data/selection.json`, so the choice is a diff somebody can argue
with. See README.md for the rules and what was checked.

Usage:
    python3 Tools/CityBuilder/build_offline_cities.py [--cache DIR] [--offline]

`--offline` uses the cache only and fails if a file is missing.
"""

from __future__ import annotations

import argparse
import csv
import io
import json
import sys
import urllib.request
import zipfile
from pathlib import Path
from zoneinfo import ZoneInfo

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
SELECTION = HERE / "data" / "selection.json"
OUTPUT = ROOT / "ThawabForGod" / "Resources" / "Cities" / "offline-cities.json"
BASE_URL = "https://download.geonames.org/export/dump/"

csv.field_size_limit(sys.maxsize)


# MARK: Downloads

def fetch(name: str, cache: Path, offline: bool) -> Path:
    """The cached copy of a GeoNames dump file, downloading it first if needed."""
    path = cache / name
    if path.exists():
        return path
    if offline:
        sys.exit(f"missing {path} and --offline was given")
    path.parent.mkdir(parents=True, exist_ok=True)
    print(f"downloading {name}", file=sys.stderr)
    with urllib.request.urlopen(BASE_URL + name) as response:
        path.write_bytes(response.read())
    return path


def read_tsv(zip_path: Path, member: str):
    """The rows of one tab-separated file inside a GeoNames zip."""
    with zipfile.ZipFile(zip_path) as archive:
        with archive.open(member) as raw:
            text = io.TextIOWrapper(raw, encoding="utf-8")
            yield from csv.reader(text, delimiter="\t", quoting=csv.QUOTE_NONE)


# MARK: Cities

def load_cities(cache: Path, offline: bool) -> dict[int, dict]:
    """cities15000, keyed by geonameid. Columns per the GeoNames readme."""
    path = fetch("cities15000.zip", cache, offline)
    cities = {}
    for row in read_tsv(path, "cities15000.txt"):
        cities[int(row[0])] = {
            "geonameid": int(row[0]),
            "name": row[1],
            "lat": float(row[4]),
            "lon": float(row[5]),
            "featureCode": row[7],
            "country": row[8],
            "population": int(row[14] or 0),
            "timeZone": row[17],
        }
    return cities


def select(cities: dict[int, dict], selection: dict) -> list[dict]:
    """The capitals and large cities of the OIC states, then the listed extras."""
    oic = set(selection["oic"])
    if len(oic) != 57:
        sys.exit(f"the OIC list has {len(oic)} members, not 57")

    minimum = selection["minimumPopulation"]
    excluded = {gid for gid, _ in selection["exclude"]}
    chosen = {
        gid: city for gid, city in cities.items()
        if city["country"] in oic
        and (city["featureCode"] == "PPLC" or city["population"] >= minimum)
        # A section of a place is part of a city that is listed in its own right.
        and city["featureCode"] != "PPLX"
        and gid not in excluded
    }

    for gid, note in selection["extra"]:
        city = cities.get(gid)
        if city is None:
            sys.exit(f"extra {gid} ({note}) is not in cities15000")
        # The note names what the id was meant to be. Saying what it is catches a wrong id.
        print(f"extra {gid}: {city['name']} ({city['country']}) — {note}", file=sys.stderr)
        chosen[gid] = city

    return list(chosen.values())


# MARK: Names

def best_name(candidates: list[tuple]) -> str | None:
    """GeoNames' preferred name for a language, else its short name, else the first plain one.

    Each candidate is (name, isPreferred, isShort, isColloquial, isHistoric). Colloquial and
    historic names are never chosen: a reader searching for a city types what it is called now.
    """
    usable = [c for c in candidates if not c[3] and not c[4]]
    for rank in (lambda c: c[1] and not c[2], lambda c: c[1], lambda c: c[2], lambda c: True):
        for candidate in usable:
            if rank(candidate):
                return candidate[0]
    return None


def load_names(countries: set[str], wanted: set[int], cache: Path, offline: bool) -> dict:
    """English and Arabic candidates per geonameid, from each country's alternate names."""
    names: dict[int, dict[str, list[tuple]]] = {}
    for country in sorted(countries):
        path = fetch(f"alternatenames/{country}.zip", cache, offline)
        for row in read_tsv(path, f"{country}.txt"):
            if len(row) < 8:
                continue
            gid, language = int(row[1]), row[2]
            if gid not in wanted or language not in ("en", "ar"):
                continue
            flag = lambda i: len(row) > i and row[i] == "1"
            names.setdefault(gid, {}).setdefault(language, []).append(
                (row[3].strip(), flag(4), flag(5), flag(6), flag(7))
            )
    return names


# MARK: Output

def build(cache: Path, offline: bool) -> list[dict]:
    selection = json.loads(SELECTION.read_text(encoding="utf-8"))
    cities = select(load_cities(cache, offline), selection)
    names = load_names(
        {c["country"] for c in cities}, {c["geonameid"] for c in cities}, cache, offline
    )
    overrides = {k: v for k, v in selection.get("names", {}).items() if not k.startswith("_")}

    rows, unnamed = [], []
    for city in cities:
        gid = city["geonameid"]
        candidates = names.get(gid, {})
        override = overrides.get(str(gid), {})
        name_en = override.get("en") or best_name(candidates.get("en", [])) or city["name"]
        name_ar = override.get("ar") or best_name(candidates.get("ar", []))
        if not name_ar:
            unnamed.append(f"{gid} {city['name']} ({city['country']})")
            continue
        rows.append({
            "id": str(gid),
            "nameEN": name_en,
            "nameAR": name_ar,
            "country": city["country"],
            "lat": round(city["lat"], 4),
            "lon": round(city["lon"], 4),
            "timeZoneID": city["timeZone"],
            "_population": city["population"],
        })

    if unnamed:
        sys.exit("no Arabic name; add one under \"names\":\n  " + "\n  ".join(unnamed))

    # Most populous first: the order the app shows a country's cities in, which is why the
    # file's order is part of its meaning.
    rows.sort(key=lambda r: (-r["_population"], r["id"]))
    for row in rows:
        del row["_population"]

    validate(rows)
    return rows


def validate(rows: list[dict]) -> None:
    """The checks the app's tests repeat, run here so a bad file is never written."""
    ids = [r["id"] for r in rows]
    if len(ids) != len(set(ids)):
        sys.exit("duplicate ids")
    for row in rows:
        ZoneInfo(row["timeZoneID"])  # raises on a zone this system does not know
        if not (-90 <= row["lat"] <= 90 and -180 <= row["lon"] <= 180):
            sys.exit(f"{row['id']} has coordinates out of range")
        if not row["nameEN"].strip() or not row["nameAR"].strip():
            sys.exit(f"{row['id']} has an empty name")
    if not 150 <= len(rows) <= 250:
        print(f"warning: {len(rows)} cities, outside the planned 150–250", file=sys.stderr)


def write(rows: list[dict]) -> None:
    """One city per line, so a rebuild's diff reads city by city."""
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    lines = [json.dumps(row, ensure_ascii=False, separators=(", ", ": ")) for row in rows]
    OUTPUT.write_text("[\n  " + ",\n  ".join(lines) + "\n]\n", encoding="utf-8")
    print(f"wrote {len(rows)} cities to {OUTPUT.relative_to(ROOT)}", file=sys.stderr)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--cache", type=Path, default=HERE / ".cache")
    parser.add_argument("--offline", action="store_true")
    args = parser.parse_args()
    write(build(args.cache, args.offline))


if __name__ == "__main__":
    main()
