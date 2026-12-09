//
//  TranslationDocumentTests.swift
//  ThawabForGodTests
//

import Testing
@testable import ThawabForGod

/// How a translation's text is split into what the reader draws: footnote tokens and italics.
struct TranslationDocumentTests {

    /// Every token in a line is found, in order, and numbered from 1 among those that have a note;
    /// one whose note is missing is dropped without taking a number.
    @Test func footnotesAreNumberedInReadingOrderAndAMissingNoteIsDropped() {
        let document = TranslationDocument(
            text: "In the name[[fn:a]] of God,[[fn:gone]] the *Merciful*[[fn:b]].",
            footnotes: ["a": "First", "b": "Second"]
        )

        #expect(document.pieces == [
            .text("In the name", italic: false),
            .footnote(number: 1, id: "a", note: "First"),
            .text(" of God,", italic: false),
            .text(" the ", italic: false),
            .text("Merciful", italic: true),
            .footnote(number: 2, id: "b", note: "Second"),
            .text(".", italic: false)
        ])
        #expect(document.plainText == "In the name of God, the Merciful.")
    }

    /// Text without a token is one plain run.
    @Test func textWithoutTokensIsOneRun() {
        let document = TranslationDocument(text: "Tr 1", footnotes: [:])
        #expect(document.pieces == [.text("Tr 1", italic: false)])
        #expect(document.footnotes.isEmpty)
    }
}
