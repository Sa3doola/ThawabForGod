//
//  SeparatedAyahRow.swift
//  ThawabForGod
//

import SwiftUI

/// One ayah: its words in the reader's face and size, then its end-of-ayah marker, then every
/// installed translation under it.
///
/// The translations sit **beside the Arabic, not inside its tap target**, so a footnote number takes
/// its own tap rather than opening the panel.
///
/// **Equatable, and drawn through `.equatable()`.** A body here builds the ayah's attributed
/// paragraph and its VoiceOver text, and the list builds dozens of rows, so a row is redrawn only
/// when what it shows changed. `onSelect` is left out of the comparison: a closure has no equality,
/// and the reader's forwards to the same coordinator, so a row kept with an earlier one still
/// selects the same way. Its marks change through observation, which `.equatable()` does not block.
struct SeparatedAyahRow: View, Equatable {
    let ayah: Ayah
    let surahName: String
    let textSize: Double
    let translations: [AyahPanelTranslation]
    let isSelected: Bool
    /// The reader's marks; the row builds its own snapshot in `body` so the store is observed here.
    var marks: QuranAyahMarks = .none
    /// Called with this row's ayah. Taken whole rather than as a per-row closure built by the list.
    let onSelect: (VerseReference) -> Void

    static func == (lhs: SeparatedAyahRow, rhs: SeparatedAyahRow) -> Bool {
        lhs.ayah == rhs.ayah && lhs.surahName == rhs.surahName && lhs.textSize == rhs.textSize
            && lhs.translations == rhs.translations && lhs.isSelected == rhs.isSelected && lhs.marks == rhs.marks
    }

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.readingPalette) private var palette
    @Environment(\.quranFaces) private var faces
    @Environment(\.readingStyle) private var style
    /// The multiplier `readingFont(size:)` applies to the words, so the marker and the fallback
    /// stretches — whose faces are named inside the attributed string, where that modifier cannot
    /// reach — grow with them. The translations' size takes it too.
    @ScaledMetric(relativeTo: .title3) private var typeScale: CGFloat = 1

    var body: some View {
        // Called at the top level of this leaf's body, so the store's dictionaries are observed here.
        let snapshot = marks.snapshot(of: [ayah.id])
        let highlight = snapshot.highlight(ayah.id)
        return VStack(spacing: 0) {
            Text(paragraph)
                .readingFont(size: textSize)
                .foregroundStyle(palette.text)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 14)
                .padding(.horizontal, 8)
                .background(highlight.map { palette.highlight($0) } ?? .clear, in: .rect(cornerRadius: 8))
                .background(isSelected ? palette.selection : .clear, in: .rect(cornerRadius: 8))
                .overlay(alignment: .topTrailing) {
                    markIndicators(snapshot)
                }
                .contentShape(.rect)
                .onTapGesture(perform: select)
            ForEach(translations) { item in
                TranslationTextView(item: item, fontSize: max(14, textSize * 0.6) * typeScale)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 14)
            }
            Rectangle()
                .fill(palette.divider)
                .frame(height: 1)
        }
        // One VoiceOver element per ayah: the reference, then the Arabic, then each translation.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(l10n.string(.quranSurahAyah, surahName, l10n.string(ayah.id.verse, grouped: false))))
        .accessibilityValue(Text(verbatim: ([ayah.text] + translations.map(\.document.plainText)).joined(separator: "\n")))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
        .ayahMarksAccessibility(snapshot, ayah: ayah.id)
    }

    private func select() { onSelect(ayah.id) }

    /// Note and bookmark icons at the row's outer top corner. Decorative: VoiceOver reads the marks
    /// as custom content instead.
    @ViewBuilder
    private func markIndicators(_ snapshot: QuranAyahMarkSnapshot) -> some View {
        let hasNote = snapshot.note(ayah.id) != nil
        let isBookmarked = snapshot.isBookmarked(ayah.id)
        if hasNote || isBookmarked {
            HStack(spacing: 4) {
                if hasNote { Image(systemName: "note.text") }
                if isBookmarked { Image(systemName: "bookmark.fill") }
            }
            .appFont(.caption)
            .foregroundStyle(palette.ornament)
            .padding(4)
            .accessibilityHidden(true)
        }
    }

    /// The words, a no-break space, then the marker — one paragraph, so the marker wraps with its
    /// ayah and a line never starts with a lone number.
    ///
    /// **The marker is always KFGQPC Hafs, whichever face the words are in.** The marker's text is
    /// the ayah number in Arabic-Indic digits, which Hafs draws as one ornamented end-of-ayah glyph;
    /// Amiri would draw three bare digits. The words carry no font of their own and take the reader's
    /// face from `readingFont(size:)`, except the few stretches KFGQPC Hafs cannot draw (the
    /// silent-letter mark of the public text), which `QuranAyahText` names as Amiri Quran. The
    /// characters are the stored ones either way; only the marker and those stretches name a face.
    private var paragraph: AttributedString {
        let scaledSize = textSize * Double(typeScale)
        var text = QuranAyahText.attributed(
            ayah.text,
            face: style.font,
            scaledSize: scaledSize,
            hafsIsRegistered: faces.contains(.ayahText)
        )
        guard !ayah.marker.isEmpty else { return text }
        var marker = AttributedString(ayah.marker)
        marker.font = faces.contains(.ayahText)
            ? ReaderFont.kfgqpcHafs.font(size: scaledSize)
            : nil
        text.append(AttributedString("\u{00A0}"))
        text.append(marker)
        return text
    }
}
