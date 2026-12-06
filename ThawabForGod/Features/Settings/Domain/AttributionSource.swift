//
//  AttributionSource.swift
//  ThawabForGod
//

import Foundation

/// One bundled data set or dependency, and where it came from.
///
/// The app ships other people's work — a transcription of Hisn al-Muslim, two libraries, a list
/// of the divine names compiled from public sources — and saying so in the app rather than only
/// in a repository README is part of using it. This is that list, as data.
///
/// Everything user-facing is an `L10nKey`, including the lines that are mostly proper nouns:
/// a translator may well want to write "سين العربية" where English writes "Seen Arabic", and a
/// hardcoded string would take that decision away from them.
nonisolated struct AttributionSource: Identifiable, Sendable {
    let id: String

    /// What the data set is, in the app's own terms — "Morning & Evening Adhkar".
    let titleKey: L10nKey

    /// Who made it, and the name it goes by upstream.
    let attributionKey: L10nKey

    /// The licence it is used under, or the fact that the position is unsettled.
    let licenceKey: L10nKey

    /// A caveat the reader is entitled to before trusting the content — that the text has not
    /// been checked by a scholar, that a translation is one reading among several. `nil` where
    /// there is nothing to warn about.
    let noteKey: L10nKey?

    /// Where it can be read in full. Optional because the tasbih presets have no upstream.
    let url: URL?

    /// The name of a licence text bundled under `Resources/Licenses`, without its `.txt`, for a
    /// source whose licence has to travel with it — every font does. `nil` where the licence is
    /// a standard one the row's name is enough to find, or where there is none.
    var licenceFile: String? = nil
}

nonisolated extension AttributionSource {
    /// Every source the app ships, in the order a reader is likely to care about: the religious
    /// content first, the libraries after.
    ///
    /// The two unverified notes here are not placeholders — they are the standing warnings from
    /// `Resources/Corpus/README.md`, which says in as many words that neither the adhkar text nor
    /// the English meanings of the divine names may ship as verified in V1. Surfacing them is how
    /// the app stops making a claim it cannot support.
    ///
    /// `URL(string:)!` is force-unwrapped on purpose: these are literals in this file, so a nil
    /// is a typo made by whoever edits it and belongs at the top of the first launch, not in a
    /// silently empty row.
    static let all: [AttributionSource] = all(includingMushafData: false)

    /// The list for a build. With `includingMushafData` (a database that carries Mushaf pages) the
    /// Tanzil Quran row gives way to the KFGQPC text and layout, and the QUL fonts are added.
    /// Both are `licenceUnsettled` until the requests to KFGQPC and QUL are answered: saying so is
    /// the honest version. A Tanzil-only build never names either.
    static func all(includingMushafData: Bool) -> [AttributionSource] {
        var list = base
        guard includingMushafData, let index = list.firstIndex(where: { $0.id == "quran" }) else {
            return list
        }
        list[index] = AttributionSource(
            id: "quran-mushaf",
            titleKey: .sourceQuranMushafTitle,
            attributionKey: .sourceQuranMushafAttribution,
            licenceKey: .licenceUnsettled,
            noteKey: nil,
            url: URL(string: "https://qul.tarteel.ai")!
        )
        list.insert(
            AttributionSource(
                id: "qul-fonts",
                titleKey: .sourceQULFontsTitle,
                attributionKey: .sourceQULFontsAttribution,
                licenceKey: .licenceUnsettled,
                noteKey: nil,
                url: URL(string: "https://qul.tarteel.ai")!
            ),
            at: index + 1
        )
        return list
    }

    private static let base: [AttributionSource] = [
        // First, and with no note: unlike everything below it, the Quran text is not
        // best-effort data this project reshaped and hopes is right. Tanzil publish it as
        // verified and monitored, it is used verbatim, and their terms require the source to
        // be named and linked — which is what this row is.
        AttributionSource(
            id: "quran",
            titleKey: .sourceQuranTitle,
            attributionKey: .sourceQuranAttribution,
            licenceKey: .licenceCCBY,
            noteKey: nil,
            url: URL(string: "https://tanzil.net")!,
            licenceFile: "TanzilQuranText-NOTICE"
        ),
        AttributionSource(
            id: "adhkar",
            titleKey: .sourceAdhkarTitle,
            attributionKey: .sourceAdhkarAttribution,
            // Unsettled rather than MIT, and that is a downgrade worth noticing. The MIT-licensed
            // 34-row data set this replaced granted redistribution outright; the transcription of
            // the whole book that ships now is published without a licence statement, as most
            // copies of it are. See `Resources/Corpus/README.md` — it needs settling before V1.
            licenceKey: .licenceUnsettled,
            noteKey: .sourceAdhkarNote,
            url: URL(string: "https://hisnmuslim.com")!
        ),
        AttributionSource(
            id: "names",
            titleKey: .sourceNamesTitle,
            attributionKey: .sourceNamesAttribution,
            licenceKey: .licenceUnsettled,
            noteKey: .sourceNamesNote,
            url: URL(string: "https://github.com/KabDeveloper/99-Names-Of-Allah")!
        ),
        // The Unlicense covers what the mirror's author could give away, which is not the
        // narrations — those are public domain on their own account, having been compiled in the
        // 9th century. The row names the mirror because that is where the text came from, and
        // the note says what agreeing mirrors do and do not establish.
        AttributionSource(
            id: "hadith",
            titleKey: .sourceHadithTitle,
            attributionKey: .sourceHadithAttribution,
            licenceKey: .licencePublicDomain,
            noteKey: .sourceHadithNote,
            url: URL(string: "https://github.com/fawazahmed0/hadith-api")!
        ),
        AttributionSource(
            id: "tasbih",
            titleKey: .sourceTasbihTitle,
            attributionKey: .sourceTasbihAttribution,
            licenceKey: .licenceNone,
            noteKey: nil,
            url: nil
        ),
        // The faces. Each carries its licence text, because the OFL and the KFGQPC terms both
        // require the licence to accompany the font — and a row naming a licence the reader
        // cannot open does not meet that.
        AttributionSource(
            id: "font-kfgqpc",
            titleKey: .sourceKFGQPCTitle,
            attributionKey: .sourceKFGQPCAttribution,
            licenceKey: .licenceKFGQPC,
            noteKey: nil,
            url: URL(string: "https://qurancomplex.gov.sa")!,
            licenceFile: "KFGQPC-EULA"
        ),
        AttributionSource(
            id: "font-amiri",
            titleKey: .sourceAmiriTitle,
            attributionKey: .sourceAmiriAttribution,
            licenceKey: .licenceOFL,
            noteKey: nil,
            url: URL(string: "https://github.com/aliftype/amiri")!,
            licenceFile: "AmiriQuran-OFL"
        ),
        AttributionSource(
            id: "font-plex",
            titleKey: .sourcePlexTitle,
            attributionKey: .sourcePlexAttribution,
            licenceKey: .licenceOFL,
            noteKey: nil,
            url: URL(string: "https://github.com/IBM/plex")!,
            licenceFile: "IBMPlexSansArabic-OFL"
        ),
        // The moon drawn on the calendar: NASA SVS's CGI Moon Kit (svs.gsfc.nasa.gov/4720).
        AttributionSource(
            id: "moon-image",
            titleKey: .sourceMoonImageTitle,
            attributionKey: .sourceMoonImageAttribution,
            licenceKey: .licenceNASA,
            noteKey: nil,
            url: URL(string: "https://svs.gsfc.nasa.gov/4720")!
        ),
        AttributionSource(
            id: "meeus",
            titleKey: .sourceMeeusTitle,
            attributionKey: .sourceMeeusAttribution,
            licenceKey: .licencePublishedAlgorithm,
            noteKey: nil,
            url: nil
        ),
        // The offline city list. CC BY 4.0 asks for the source, the licence and a statement of
        // what was changed, which is what the three keys say; `Tools/CityBuilder/README.md` lists
        // the changes themselves.
        AttributionSource(
            id: "cities",
            titleKey: .sourceCitiesTitle,
            attributionKey: .sourceCitiesAttribution,
            licenceKey: .licenceCCBY4,
            noteKey: .sourceCitiesNote,
            url: URL(string: "https://www.geonames.org")!
        ),
        AttributionSource(
            id: "adhan",
            titleKey: .sourceAdhanTitle,
            attributionKey: .sourceAdhanAttribution,
            licenceKey: .licenceMIT,
            noteKey: nil,
            url: URL(string: "https://github.com/batoulapps/adhan-swift")!
        ),
        AttributionSource(
            id: "grdb",
            titleKey: .sourceGRDBTitle,
            attributionKey: .sourceGRDBAttribution,
            licenceKey: .licenceMIT,
            noteKey: nil,
            url: URL(string: "https://github.com/groue/GRDB.swift")!
        )
    ]
}
