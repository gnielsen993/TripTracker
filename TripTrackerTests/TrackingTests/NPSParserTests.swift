//
//  NPSParserTests.swift
//  TripTrackerTests
//
//  TDD GREEN phase — NPSDataActor.decodeParks + insertParks behaviors verified.
//  decodeParks(from:) was implemented in Plan 03-01 and passes immediately.
//  modelActorInsertsParks uses the testable insertParks(_:) path added in 03-05
//  to assert NationalPark records are persisted in an in-memory container.
//  Referenced by: 03-01 PLAN.md Task 3, 03-05 PLAN.md Task 1
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct NPSParserTests {

    // In-memory container helper — never touches disk or CloudKit
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV2.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // Sample NPS API response JSON with string-encoded coordinates (Pitfall 3)
    private let sampleJSON = """
    {
        "data": [
            {
                "parkCode": "zion",
                "name": "Zion",
                "fullName": "Zion National Park",
                "description": "A stunning canyon in Utah.",
                "latitude": "37.29",
                "longitude": "-113.05",
                "states": "UT"
            }
        ]
    }
    """.data(using: .utf8)!

    // TRACK-05: Decode NPS response with string coordinates
    @Test func decodesStringCoordinates() throws {
        let parks = try NPSDataActor.decodeParks(from: sampleJSON)
        #expect(parks.count == 1)
        // Verify string coordinates decode correctly and convert to Double
        #expect(Double(parks[0].latitude) == 37.29)
    }

    // TRACK-05: @ModelActor inserts NationalPark records via the testable insertParks(_:) path.
    // Uses an in-memory container — no network call, no disk I/O, fully deterministic.
    @Test func modelActorInsertsParks() async throws {
        let container = try makeContainer()
        let actor = NPSDataActor(modelContainer: container)

        // Decode sample parks and insert via the shared, testable path
        let parks = try NPSDataActor.decodeParks(from: sampleJSON)
        try await actor.insertParks(parks)

        // Verify NationalPark records were persisted in the in-memory store
        let context = ModelContext(container)
        let inserted = try context.fetch(FetchDescriptor<NationalPark>())
        #expect(inserted.count == 1)
        #expect(inserted[0].parkCode == "zion")
        #expect(inserted[0].latitude == 37.29)
        #expect(inserted[0].longitude == -113.05)
    }

    // TRACK-05: Parks with un-parseable coordinates are skipped — guard, not crash (Pitfall 3)
    @Test func skipsParksWithInvalidCoordinates() async throws {
        let badJSON = """
        {
            "data": [
                {
                    "parkCode": "bad",
                    "name": "Bad Park",
                    "fullName": "Bad Park",
                    "description": "No coordinates.",
                    "latitude": "",
                    "longitude": "",
                    "states": "XX"
                },
                {
                    "parkCode": "zion",
                    "name": "Zion",
                    "fullName": "Zion National Park",
                    "description": "Good park.",
                    "latitude": "37.29",
                    "longitude": "-113.05",
                    "states": "UT"
                }
            ]
        }
        """.data(using: .utf8)!

        let container = try makeContainer()
        let actor = NPSDataActor(modelContainer: container)
        let parks = try NPSDataActor.decodeParks(from: badJSON)
        try await actor.insertParks(parks)

        let context = ModelContext(container)
        let inserted = try context.fetch(FetchDescriptor<NationalPark>())
        // Only the park with valid coordinates should be inserted
        #expect(inserted.count == 1)
        #expect(inserted[0].parkCode == "zion")
    }
}
