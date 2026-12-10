//
//  QuranWidgetPublisher.swift
//  ThawabForGod
//

import Foundation

/// Writes what the two Quran widgets show into the App Group: the place last read, and the whole
/// ayah-of-the-day list with the first enabled translation (the widget picks the day itself, so it
/// can never go stale), plus a one-time copy of the Hafs and Amiri Quran fonts.
///
/// Ported from Mushaf's `WidgetPublisher`. The widget reads nothing else, so it needs no database,
/// no corpus and no network. **Texts are `Ayah.text` byte for byte** (the widget draws the markers),
/// and the corpus is never loaded for a widget: names and text come from the reader's corpus when
/// it is there, else from the repository, cached here.
///
/// Calls run one after another through a stored chain, so a position that settles in the middle of
/// a publish waits for it rather than racing it for the single snapshot value.
@MainActor
final class QuranWidgetPublisher {
    private let repository: any QuranRepositoring
    private let translations: any TranslationRepositoring
    private let settings: QuranReaderSettings
    private let reader: QuranReaderViewModel
    private let userData: QuranUserDataStore
    private let settingsStore: any SettingsStore
    private let widgets: any WidgetRefreshing
    private let fonts: any QuranWidgetFontInstalling
    private let fontURLs: [URL]
    private let appVersion: String

    private var tail: Task<Void, Never>?
    /// The snapshot as this publisher last saved it, read from the store once. This is the only
    /// writer of the key, so after the first read the store holds exactly this value, and a settled
    /// position (about one per page turn) need not decode the 100–250 KB daily list to learn it.
    private var published: QuranWidgetSnapshot?
    private var hasReadPublished = false
    private var cachedSurahs: [Surah]?
    private var cachedAyahs: [Int: [Ayah]] = [:]
    private let style = MushafStyle.madaniV2

    init(
        repository: any QuranRepositoring,
        translations: any TranslationRepositoring,
        settings: QuranReaderSettings,
        reader: QuranReaderViewModel,
        userData: QuranUserDataStore,
        settingsStore: any SettingsStore,
        widgets: any WidgetRefreshing,
        fonts: any QuranWidgetFontInstalling,
        fontURLs: [URL],
        appVersion: String
    ) {
        self.repository = repository
        self.translations = translations
        self.settings = settings
        self.reader = reader
        self.userData = userData
        self.settingsStore = settingsStore
        self.widgets = widgets
        self.fonts = fonts
        self.fontURLs = fontURLs
        self.appVersion = appVersion
    }

    // MARK: Entry points

    /// Brings the whole snapshot up to date and reloads what changed.
    func publish() async {
        await run { [self] in
            await userData.flush()
            await publishAll()
        }
    }

    /// The reader stopped on `ayah`: updates the Continue Reading entry only.
    func positionDidSettle(_ ayah: VerseReference) {
        Task { [self] in await settle(at: ayah) }
    }

    /// `positionDidSettle`, for a caller that waits for it.
    func settle(at ayah: VerseReference) async {
        await run { [self] in await publishPosition(ayah) }
    }

    /// Appends `operation` to the chain and waits for it.
    private func run(_ operation: @escaping @MainActor () async -> Void) async {
        let previous = tail
        let task = Task {
            await previous?.value
            await operation()
        }
        tail = task
        await task.value
    }

    // MARK: Publishing

    private func publishAll() async {
        let old = lastPublished()
        var snapshot = old ?? QuranWidgetSnapshot()

        if let ayah = userData.readingPosition?.ayah {
            snapshot.continueReading = await continueReading(at: ayah, keeping: old?.continueReading)
        }

        let list = await AyahOfTheDayList.bundled()
        let translation = await firstTranslation()
        // No date in the check: the widget picks the day, so most foregrounds write nothing. The app
        // version is in it because a new build may carry corrected text.
        let key = list.map { "\($0.sha256)|\($0.entries.count)|\(appVersion)|\(translation?.id.rawValue ?? "-")" }
        if let list, old?.entriesKey != key {
            snapshot.entries = await entries(list: list, translation: translation)
            snapshot.listCount = list.entries.count
            snapshot.listID = list.sha256
            snapshot.entriesKey = key
        }

        var fontInstalled = false
        if old?.fontVersion != appVersion, !fontURLs.isEmpty, await fonts.install(from: fontURLs) {
            snapshot.fontVersion = appVersion
            fontInstalled = true
        }

        commit(snapshot, old: old, fontInstalled: fontInstalled)
    }

    private func publishPosition(_ ayah: VerseReference) async {
        let old = lastPublished()
        let reading = await continueReading(at: ayah, keeping: old?.continueReading)
        // Continue Reading is all a position can change: the same place writes and reloads nothing.
        guard reading != old?.continueReading else { return }
        var snapshot = old ?? QuranWidgetSnapshot()
        snapshot.continueReading = reading
        commit(snapshot, old: old, fontInstalled: false)
    }

    private func lastPublished() -> QuranWidgetSnapshot? {
        if !hasReadPublished {
            published = QuranWidgetSnapshot.load(from: settingsStore)
            hasReadPublished = true
        }
        return published
    }

    /// Saves only a changed snapshot, and reloads only the kinds whose input changed.
    private func commit(_ snapshot: QuranWidgetSnapshot, old: QuranWidgetSnapshot?, fontInstalled: Bool) {
        guard snapshot != old else { return }
        snapshot.save(to: settingsStore)
        published = snapshot
        if fontInstalled || snapshot.continueReading != old?.continueReading {
            widgets.reload(kind: QuranWidgetKind.continueReading)
        }
        if fontInstalled || snapshot.entries != old?.entries || snapshot.listCount != old?.listCount {
            widgets.reload(kind: QuranWidgetKind.ayahOfTheDay)
        }
    }

    // MARK: Continue reading

    private func continueReading(
        at ayah: VerseReference, keeping old: QuranWidgetSnapshot.ContinueReading?
    ) async -> QuranWidgetSnapshot.ContinueReading? {
        let corpus = reader.corpus
        // Without the corpus there is no page to report. The same place keeps its old entry rather
        // than losing the page on a cold launch.
        if corpus == nil, let old, old.ayah == ayah { return old }
        guard let surah = await surah(ayah.surah, corpus: corpus) else { return old }
        let page = reader.showsMushafPages ? corpus?.pageNumber(for: ayah) : nil
        let juz = page.flatMap { corpus?.page($0)?.juz }
        return .init(
            ayah: ayah, surahNameArabic: surah.arabicName, surahNameEnglish: surah.englishName, page: page, juz: juz
        )
    }

    // MARK: Ayah of the day

    private func firstTranslation() async -> ContentPack? {
        let installed = await translations.installed()
        return ContentPackSelection.enabledPacks(installed: installed, enabled: settings.enabledTranslations).first
    }

    /// One `DailyAyah` per list entry, `index` being the entry's position. An entry that does not
    /// resolve is left out, never shifted over: that day the widget shows its empty sentence rather
    /// than another ayah.
    private func entries(list: AyahOfTheDayList, translation: ContentPack?) async -> [QuranWidgetSnapshot.DailyAyah] {
        var result: [QuranWidgetSnapshot.DailyAyah] = []
        // A translation is read a surah at a time, one query each, rather than one query per ayah:
        // the list has a couple of hundred ayahs and returns to some surahs many times.
        var translated: [Int: [VerseReference: TranslationText]] = [:]
        for (index, entry) in list.entries.enumerated() {
            var surahTranslation: [VerseReference: TranslationText] = [:]
            if let translation {
                if translated[entry.surah] == nil {
                    translated[entry.surah] = (try? await translations.texts(surah: entry.surah, pack: translation.id)) ?? [:]
                }
                surahTranslation = translated[entry.surah] ?? [:]
            }
            guard let daily = await dailyAyah(entry, index: index, translation: translation, translated: surahTranslation) else { continue }
            result.append(daily)
        }
        return result
    }

    /// One entry as the widget shows it: `Ayah.text` of each ayah, unmodified, and the plain
    /// translation of each. `nil` if any ayah does not resolve.
    private func dailyAyah(
        _ entry: AyahOfTheDayList.Entry, index: Int, translation: ContentPack?,
        translated: [VerseReference: TranslationText]
    ) async -> QuranWidgetSnapshot.DailyAyah? {
        let corpus = reader.corpus
        guard let surah = await surah(entry.surah, corpus: corpus) else { return nil }
        let available = await ayahs(inSurah: entry.surah, corpus: corpus)
        let texts = entry.verses.compactMap { reference in available.first { $0.id == reference }?.text }
        guard texts.count == entry.verses.count else { return nil }

        return .init(
            index: index, first: entry.first, lastVerse: entry.last,
            surahNameArabic: surah.arabicName, surahNameEnglish: surah.englishName, texts: texts,
            translation: translationTexts(for: entry, pack: translation, in: translated)
        )
    }

    /// The translation of every ayah of the entry, looked up in `surahTexts` (its whole surah's), or
    /// `nil` if there is no pack or any ayah is missing.
    private func translationTexts(
        for entry: AyahOfTheDayList.Entry, pack: ContentPack?, in surahTexts: [VerseReference: TranslationText]
    ) -> QuranWidgetSnapshot.Translation? {
        guard let pack else { return nil }
        var texts: [String] = []
        for reference in entry.verses {
            guard let found = surahTexts[reference] else { return nil }
            texts.append(TranslationDocument(found).plainText)
        }
        return .init(
            packID: pack.id.rawValue, nameArabic: pack.names.ar, nameEnglish: pack.names.en,
            texts: texts, isRightToLeft: pack.direction.isRightToLeft
        )
    }

    // MARK: Corpus-free lookups

    private func surah(_ number: Int, corpus: QuranCorpus?) async -> Surah? {
        if let corpus { return corpus.surah(number) }
        if cachedSurahs == nil { cachedSurahs = try? await repository.surahs(style: style.id) }
        return cachedSurahs?.first { $0.number == number }
    }

    private func ayahs(inSurah number: Int, corpus: QuranCorpus?) async -> [Ayah] {
        if let corpus { return Array(corpus.ayahs(inSurah: number)) }
        if let cached = cachedAyahs[number] { return cached }
        let loaded = (try? await repository.ayahs(surah: number, style: style.id)) ?? []
        cachedAyahs[number] = loaded
        return loaded
    }
}
