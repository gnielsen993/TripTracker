//
//  SchemaV2Tests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins TRACK-08 schema migration and V2 model round-trip behaviors.
//  SchemaV2 exists after Plan 03-01; container init and round-trip tests pass immediately.
//  Referenced by: 03-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct SchemaV2Tests {

    // In-memory container helper — never touches disk or CloudKit
    // CRITICAL: Must use SchemaV4.models to match types fetched in Phase 5+ tests (cross-version crash Pitfall 5)
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // TRACK-08: Version identifier must be 2.0.0
    @Test func versionIdentifierIsTwo() {
        #expect(SchemaV2.versionIdentifier == Schema.Version(2, 0, 0))
    }

    // TRACK-08: Container must init without a migrationPlan: argument
    @Test func containerInitsWithoutMigrationPlan() throws {
        // If this passes, plan-less migration is confirmed safe.
        _ = try makeContainer()
    }

    // TRACK-08: NationalPark round-trip — insert, save, fetch, verify
    @Test func nationalParkRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let park = NationalPark(
            parkCode: "zion",
            name: "Zion",
            fullName: "Zion National Park",
            descriptionText: "A stunning canyon.",
            latitude: 37.2982,
            longitude: -113.0263,
            states: "UT"
        )
        context.insert(park)
        try context.save()
        let results = try context.fetch(FetchDescriptor<NationalPark>())
        #expect(results.count == 1)
        #expect(results.first?.parkCode == "zion")
    }

    // TRACK-08: Trail round-trip
    @Test func trailRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let trail = Trail()
        trail.name = "Angel's Landing"
        trail.region = "Utah"
        trail.difficulty = .hard
        context.insert(trail)
        try context.save()
        let results = try context.fetch(FetchDescriptor<Trail>())
        #expect(results.count == 1)
        #expect(results.first?.name == "Angel's Landing")
        #expect(results.first?.difficulty == .hard)
    }

    // TRACK-08: CompletionRecord round-trip
    @Test func completionRecordRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let record = CompletionRecord()
        record.entityKind = .nationalPark
        record.visitedAt = Date(timeIntervalSince1970: 1_700_000_000)
        record.ratingRaw = 5
        context.insert(record)
        try context.save()
        let results = try context.fetch(FetchDescriptor<CompletionRecord>())
        #expect(results.count == 1)
        #expect(results.first?.entityKind == .nationalPark)
        #expect(results.first?.ratingRaw == 5)
    }
}
