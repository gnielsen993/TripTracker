//
//  SchemaV1Tests.swift
//  TripTrackerTests
//
//  TDD RED phase — tests reference SchemaV1 which does not exist yet.
//  These tests will fail to compile until Plan 02 ships SchemaV1.swift.
//

import Testing
import SwiftData
@testable import TripTracker

struct SchemaV1Tests {

    // In-memory container helper — never touches disk or CloudKit
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    @Test func savedPlaceRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion Narrows", type: .hike, region: "Utah")
        context.insert(place)
        try context.save()
        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.count == 1)
        #expect(results.first?.name == "Zion Narrows")
        #expect(results.first?.type == .hike)
    }

    @Test func schemaVersionIdentifier() {
        #expect(SchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
    }

    @Test func modelContainerInitializesWithCloudKitConfig() async throws {
        // D-08, FOUND-01: ModelContainer must initialize cleanly with in-memory config.
        // Real CloudKit config (.automatic) is validated on-device only.
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        _ = try ModelContainer(for: schema, configurations: [config])
        // If we reach here, initialization succeeded — no explicit assertion needed.
    }
}
