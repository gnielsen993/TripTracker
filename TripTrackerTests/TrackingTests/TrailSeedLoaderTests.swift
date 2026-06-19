//
//  TrailSeedLoaderTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins TRACK-06 trail seed loader behavior.
//  TrailSeedLoader is implemented in Plan 03-05.
//  These tests fail to compile ("use of unresolved identifier 'TrailSeedLoader'")
//  until 03-05 ships. This is the expected RED state.
//  Referenced by: 03-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct TrailSeedLoaderTests {

    // In-memory container helper — never touches disk or CloudKit
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // TRACK-06: Bundled trails.json decodes to at least 50 trail records
    // RED until TrailSeedLoader + trails.json bundled resource exist (Plan 03-05)
    // loadSeedData() is a synchronous throwing function — `await` is misleading (WR-04).
    @Test func trailJSONDecodes() throws {
        // TrailSeedLoader is implemented in Plan 03-05
        let trails = try TrailSeedLoader.loadSeedData()
        #expect(trails.count >= 50)
    }
}
