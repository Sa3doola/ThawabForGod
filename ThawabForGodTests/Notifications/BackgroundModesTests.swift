//
//  BackgroundModesTests.swift
//  ThawabForGodTests
//

#if os(iOS)
import Foundation
import Testing
@testable import ThawabForGod

/// The two keys the background refill needs, read from the **built** Info.plist.
///
/// The project generates its Info.plist and merges `ThawabForGod/Info.plist` into it, so the
/// source file is not proof of what ships. Without `fetch` the system accepts every
/// `BGAppRefreshTaskRequest` and never runs one — a failure with no error anywhere, which is how
/// the refill went unexercised until PLAN T5. The same approach as `AppIconTests`.
struct BackgroundModesTests {

    @Test func backgroundFetchIsDeclared() throws {
        let modes = try #require(Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])

        #expect(modes.contains("fetch"))
    }

    @Test @MainActor func theRefreshTaskIsPermitted() throws {
        let identifiers = try #require(
            Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String]
        )

        #expect(identifiers.contains(BackgroundRefreshScheduler.taskIdentifier))
    }
}
#endif
