import Foundation
import SwiftData
import Testing
@testable import ThawabForGod

@MainActor
struct PreTrackerRemovalMigrationTests {
    @Test func oldStoreWithPrayerCompletionsOpensWithCurrentSchema() throws {
        let fixture = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/PreTrackerRemoval/pre-tracker-removal.sqlite")
        let temporaryDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(
            at: temporaryDirectory,
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: temporaryDirectory) }

        let store = temporaryDirectory.appendingPathComponent("store.sqlite")
        try FileManager.default.copyItem(at: fixture, to: store)

        let configuration = ModelConfiguration(
            "PreTrackerRemovalMigration",
            schema: PersistenceController.schema,
            url: store,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: PersistenceController.schema,
            configurations: [configuration]
        )
        let context = ModelContext(container)
        #expect(try context.fetch(FetchDescriptor<TasbihSessionModel>()).isEmpty)
    }
}
