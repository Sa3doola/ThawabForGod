//
//  QuranAyahMarksTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// The marks the reader hands down to every page: one set per store, equal to itself, so the views
/// carrying it compare unchanged, while its lookups still answer from the store's current state.
@MainActor
struct QuranAyahMarksTests {

    private let ayah = VerseReference(surah: 2, verse: 255)

    private func makeStore() -> QuranUserDataStore {
        let repository = NoUserData()
        return QuranUserDataStore(repository: repository, positions: repository)
    }

    @Test func theStoreHandsOutOneSet() {
        let store = makeStore()
        #expect(store.marks == store.marks)
    }

    @Test func twoStoresAreDifferentSets() {
        // Both held: the comparison is by identity, which a freed store's address could repeat.
        let one = makeStore()
        let other = makeStore()
        withExtendedLifetime((one, other)) {
            #expect(one.marks != other.marks)
            #expect(one.marks != QuranAyahMarks.none)
        }
        #expect(QuranAyahMarks.none == QuranAyahMarks.none)
    }

    @Test func aSetTakenEarlierSeesLaterEdits() async {
        let store = makeStore()
        let marks = store.marks
        #expect(marks.highlight(ayah) == nil)
        store.setHighlight(.green, for: ayah)
        store.setBookmarked(true, ayah: ayah)
        store.setNote("note", for: ayah)
        #expect(marks.highlight(ayah) == .green)
        #expect(marks.isBookmarked(ayah))
        #expect(marks.noteText(ayah) == "note")
        await store.flush()
    }
}

/// A repository with nothing in it that accepts every write. Stateless, so `Sendable` as it is.
private nonisolated final class NoUserData: QuranUserDataRepositoring, QuranReadingPositionRepositoring {
    func marks() async throws -> QuranUserMarks { QuranUserMarks() }
    func setBookmarked(_ isBookmarked: Bool, ayah: VerseReference, at date: Date) async throws {}
    func setNote(_ text: String, ayah: VerseReference, at date: Date) async throws {}
    func setHighlight(_ color: HighlightColor?, ayah: VerseReference, at date: Date) async throws {}
    func removeAllMarks() async throws {}
    func readingPosition() async throws -> QuranReadingPosition? { nil }
    func recordReadingPosition(_ ayah: VerseReference, at date: Date) async throws {}
}
