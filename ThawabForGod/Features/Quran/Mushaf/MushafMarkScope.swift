//
//  MushafMarkScope.swift
//  ThawabForGod
//

/// The selection and the highlights as one page or one line sees them: only what concerns its own
/// ayahs.
///
/// A selection is one ayah on one or two lines of one page, but every built page and every line on
/// it used to be handed the reader's whole selection, so a tap changed the inputs of all of them and
/// SwiftUI redrew each. Narrowed, a page or a line the tap did not touch is handed the same values
/// as before (`nil`, the same few colours) and is skipped. Nothing is drawn differently: a line only
/// ever compared its own items' ayahs against these.
nonisolated extension MushafPage {
    /// `selected` when it has words on this page, else `nil`.
    func selection(_ selected: VerseReference?) -> VerseReference? {
        guard let selected else { return nil }
        return lines.contains { $0.contains(selected) } ? selected : nil
    }
}

nonisolated extension MushafLine {
    /// Whether one of this line's segments belongs to `ayah`.
    func contains(_ ayah: VerseReference) -> Bool {
        segments.contains { $0.reference == ayah }
    }

    /// `selected` when it is on this line, else `nil`.
    func selection(_ selected: VerseReference?) -> VerseReference? {
        guard let selected else { return nil }
        return contains(selected) ? selected : nil
    }

    /// The colours of this line's own ayahs, out of the page's.
    func highlights(in all: [VerseReference: HighlightColor]) -> [VerseReference: HighlightColor] {
        guard !all.isEmpty else { return [:] }
        var result: [VerseReference: HighlightColor] = [:]
        for segment in segments {
            let ayah = segment.reference
            if let color = all[ayah] { result[ayah] = color }
        }
        return result
    }
}
