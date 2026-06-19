//
//  MarkVisitedTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins TRACK-01 mark-visited and un-mark behaviors.
//  References free functions markVisited(_:on:) and unmarkVisited(_:) that are
//  implemented in Plan 03-04. These tests will fail to compile until 03-04 ships.
//  Referenced by: 03-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct MarkVisitedTests {

    // In-memory container helper — never touches disk or CloudKit
    // CRITICAL: Must use SchemaV4.models to match types fetched in Phase 5+ tests (cross-version crash Pitfall 5)
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // TRACK-01: markVisited sets status to .visited and records a date
    @Test func markVisitedSetsStatusAndDate() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion Narrows")
        context.insert(place)
        try context.save()

        let testDate = Date(timeIntervalSince1970: 1_700_000_000)
        // markVisited(_:on:) is implemented in Plan 03-04
        markVisited(place, on: testDate)

        #expect(place.status == .visited)
        #expect(place.visitedAt != nil)
    }

    // TRACK-01: unmarkVisited clears the date and resets status to .saved
    @Test func unmarkClearsDateAndResetsStatus() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "The Wave")
        place.status = .visited
        place.visitedAt = Date()
        context.insert(place)
        try context.save()

        // unmarkVisited(_:) is implemented in Plan 03-04
        unmarkVisited(place)

        #expect(place.status == .saved)
        #expect(place.visitedAt == nil)
    }
}
