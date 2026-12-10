//
//  QuranAyahMarks.swift
//  ThawabForGod
//

/// The reader's own marks on the ayahs — highlights, bookmarks and notes — as both readers draw them.
///
/// Lookups rather than a dictionary because the pages ask per ayah, synchronously, while they
/// draw: the reader's user data answers from an in-memory cache it keeps on the main actor. Call
/// them only at the top level of a leaf view's `body` (or build a snapshot there), so the store's
/// dictionaries are observed by that view.
///
/// **Equal when they ask the same source.** Every view between the reader and the pages carries
/// one, and closures have no equality, so a fresh set on each pass counted as a change at every
/// level. The store builds its set once and the comparison is by who answers: a change of the marks
/// themselves reaches the leaves through observation, not through this value.
struct QuranAyahMarks: Equatable {
    /// Who answers the lookups, for the comparison only. An identifier rather than a reference, so
    /// the store's own set does not keep it alive; the source must outlive the set, as the store —
    /// one per process — does.
    private let source: ObjectIdentifier
    let highlight: (VerseReference) -> HighlightColor?
    let isBookmarked: (VerseReference) -> Bool
    /// The note's text, for VoiceOver and the row's indicator.
    let noteText: (VerseReference) -> String?

    init(
        source: AnyObject,
        highlight: @escaping (VerseReference) -> HighlightColor?,
        isBookmarked: @escaping (VerseReference) -> Bool,
        noteText: @escaping (VerseReference) -> String?
    ) {
        self.source = ObjectIdentifier(source)
        self.highlight = highlight
        self.isBookmarked = isBookmarked
        self.noteText = noteText
    }

    func hasNote(_ ayah: VerseReference) -> Bool { noteText(ayah) != nil }

    static let none = QuranAyahMarks(
        source: NoMarks.shared, highlight: { _ in nil }, isBookmarked: { _ in false }, noteText: { _ in nil }
    )

    static func == (lhs: QuranAyahMarks, rhs: QuranAyahMarks) -> Bool { lhs.source == rhs.source }

    /// The source of `none`: lives for the process, so its identifier is never reused.
    private final class NoMarks {
        static let shared = NoMarks()
    }

    /// The marks of `ayahs` as plain values, for passing below the view that observed them.
    func snapshot(of ayahs: some Sequence<VerseReference>) -> QuranAyahMarkSnapshot {
        var result = QuranAyahMarkSnapshot()
        for ayah in ayahs {
            if let color = highlight(ayah) { result.highlights[ayah] = color }
            if isBookmarked(ayah) { result.bookmarked.insert(ayah) }
            if let text = noteText(ayah) { result.notes[ayah] = text }
        }
        return result
    }
}

/// The marks on one page or row, as values: comparable, so a page whose marks did not change is
/// not redrawn, and free of closures, so nothing below it reads the store.
nonisolated struct QuranAyahMarkSnapshot: Equatable, Sendable {
    var highlights: [VerseReference: HighlightColor] = [:]
    var bookmarked: Set<VerseReference> = []
    var notes: [VerseReference: String] = [:]

    static let empty = QuranAyahMarkSnapshot()

    func highlight(_ ayah: VerseReference) -> HighlightColor? { highlights[ayah] }
    func isBookmarked(_ ayah: VerseReference) -> Bool { bookmarked.contains(ayah) }
    func note(_ ayah: VerseReference) -> String? { notes[ayah] }

    /// Some ayah in the snapshot is bookmarked: the page's ribbon.
    var hasBookmark: Bool { !bookmarked.isEmpty }
}
