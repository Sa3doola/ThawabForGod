# CityBuilder

Builds `ThawabForGod/Resources/Cities/offline-cities.json`, the cities a reader can pick when the
device will not or cannot say where it is (no location permission, or no network for a map). The
app reads it through `BundledOfflineCityRepository` (`Core/Location`). Onboarding offers a few of
its cities as chips; the Prayer Settings sheet searches the whole list (T11).

```bash
python3 Tools/CityBuilder/build_offline_cities.py            # downloads into .cache/ when missing
python3 Tools/CityBuilder/build_offline_cities.py --offline  # cache only
```

Python 3.9+ and the standard library. The output is deterministic for a given download, one city
per line, most populous first.

## Source and licence

[GeoNames](https://www.geonames.org), **CC BY 4.0**. Credited in Settings → Sources (`AttributionSource`
id `cities`). That row names the source and the licence, and says the data was changed, which the
licence asks for. The changes are listed below.

Files read (cached in `.cache/`, which is git-ignored):

| File | Gives |
|---|---|
| `cities15000.zip` | Every place of 15,000 people or more: name, coordinates, country, population, IANA zone, feature code (`PPLC` = capital) |
| `alternatenames/<CC>.zip` | English and Arabic names, one file per country that has a selected city |

## Which cities (`data/selection.json`)

1. **Every capital** (`PPLC`) and **every city of 1,000,000 or more** in the 57 OIC member states.
2. **Minus districts of a city already listed**: GeoNames sections (`PPLX`) by rule, and three
   districts by id under `exclude` (Abobo / Abidjan, Camayenne / Conakry, Sadr City / Baghdad).
3. **Plus `extra`**, by GeoNames id:
   - large Muslim communities outside the OIC (the UK, France, Germany, the Low Countries,
     Scandinavia, Iberia, Italy, the Balkans, North America, Australasia, Russia, India, Singapore,
     Sri Lanka, East and Southern Africa, China);
   - Jerusalem and Gaza.

   The script prints each extra's GeoNames name beside the note in the file, so a wrong id shows.

**Palestine.** GeoNames has no capital row for Palestine. The list uses its *East Jerusalem* row
(id 7303419, country `PS`, zone `Asia/Hebron`), which contains the Haram al-Sharif, and names it
"Jerusalem (Al-Quds)" / القدس.

Result: 209 cities. The plan asked for 150–250.

## What was changed from GeoNames

All in `data/selection.json` under `names`, so each change is a reviewable line.

- **Names chosen.** English and Arabic each take GeoNames' preferred name, else its short name,
  else the first one. Historic and colloquial names are never used.
- **18 Arabic names added** (`_arabicAdded`). GeoNames had only Persian or Urdu names, or only a
  historic one (Astana's is filed under its 2019–2022 name). They are spelled as Arabic Wikipedia and
  the Arabic press write them.
- **English names corrected** (`_corrected`):
  - Makkah and Madinah, as the app spells them.
  - Dubai, Sharjah, Kazan, Hyderabad, Rangpur, Frankfurt and Urumqi, without GeoNames' suffixes or
    transliteration marks.
  - Shubra El Kheima.
  - Washington.
- **Arabic names corrected** (`_corrected`):
  - A missing article: الخرطوم, الرباط, البصرة.
  - A Persian ی: حيدر آباد.
  - Full vowelling removed: طرابلس.
  - A name for the wrong place: Benin City (بنين سيتي, not the country), Sharjah (الشارقة, not the
    emirate), المدينة المنورة.
  - A typo: جورج تاون.
  - The modern form where GeoNames had an archaic one: كولونيا, سكوبيه, قيصري, غازي عنتاب.
  - The usual spellings for a few more: إسطنبول, الجزائر العاصمة, إنجامينا, كويتا, فريتاون,
    مايدوغوري, بوغور, زنجبار.
- **Coordinates rounded** to four decimal places (about 11 m).

The one vowel mark kept is the shadda in عمّان (Amman), which tells it apart from عُمان (Oman);
search ignores it.

## Review status

> **The Arabic names have been checked by this project, not by a native-speaker reviewer.** That
> check covered every row: script, article, wrong-place names, Persian letters (tests enforce the
> mechanical part). It is not a sign-off, and they should get one before V1 ships. This is the same
> standard `Resources/Corpus/README.md` sets for the corpus.

Names worth a reader's look in particular, because they are transliterations of names with no
settled Arabic form:

- Indonesia: تانغيرانغ, جنوب تانغيرانغ, بيكانبارو, بندر لامبونغ, ديبوك, باندونج, باليمبانج, سيمارانج
- Pakistan: غوجرانوالا, بنو
- Nigeria: أونيتشا, آبا
- Senegal: بيكين
- Bangladesh: رانجبور, غازيبور

The `ng` sound is spelled both غ and ج across the list, as the press does. Settling on one is a
reviewer's call.

## Changing the list

1. Edit `data/selection.json`: add an id under `extra`, a district under `exclude`, or a name under
   `names`.
2. Run the script.
3. Run `OfflineCityDatasetTests`. It repeats the script's checks on the bundled file:
   - decodes;
   - 150–250 rows;
   - unique ids;
   - valid zones;
   - coordinates in range;
   - both names present;
   - Arabic script only.

The id is GeoNames' `geonameid`. A manual pick stores it, so **never renumber**. A city dropped
from the list still works for anyone who picked it, from its stored coordinates.
