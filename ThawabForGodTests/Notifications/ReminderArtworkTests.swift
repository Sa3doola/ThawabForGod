//
//  ReminderArtworkTests.swift
//  ThawabForGodTests
//

import Foundation
import ImageIO
import Testing
@testable import ThawabForGod

/// The banner's thumbnail as a file: small, a JPEG, and a fresh copy per call.
@MainActor
struct ReminderArtworkTests {

    /// Each call hands out its own file, because the attachment that takes it *moves* it — and
    /// that file is a thumbnail-sized JPEG rather than the 768-pixel PNG it used to be.
    @Test func eachCallIsASmallFreshJPEG() throws {
        let artwork = ReminderArtwork(settingsStore: InMemorySettingsStore())

        let first = try #require(artwork.artwork(for: .fajr))
        let second = try #require(artwork.artwork(for: .fajr))
        defer {
            try? FileManager.default.removeItem(at: first)
            try? FileManager.default.removeItem(at: second)
        }

        #expect(first != second)
        #expect(first.pathExtension == "jpg")

        // About 7 KB, measured; the PNG this replaced was about 750 KB.
        let data = try Data(contentsOf: first)
        #expect(data.count < 100_000)

        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        #expect(CGImageSourceGetType(source) as String? == "public.jpeg")
        let properties = try #require(
            CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        )
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 192)
    }

    /// The accent is drawn into the picture, so a new one has to read as a change to the refill.
    @Test func theSignatureFollowsTheAccent() throws {
        let store = InMemorySettingsStore()
        let artwork = ReminderArtwork(settingsStore: store)
        let before = artwork.signature

        let other = try #require(AccentPalette.allCases.first { $0 != .fallback })
        store.set(other.rawValue, for: .accentPalette)

        #expect(artwork.signature != before)
    }
}
