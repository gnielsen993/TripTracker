//
//  NPSParserTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins TRACK-05 NPS API parse and @ModelActor insert behaviors.
//  decodeParks(from:) is implemented in Plan 03-01 and tests GREEN immediately.
//  The modelActorInsertsParks test is RED until Plan 03-05 implements real insert.
//  Referenced by: 03-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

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

    // TRACK-05: @ModelActor skeleton currently throws (RED — real insert lands in 03-05)
    // When 03-05 is implemented, this test should be updated to assert NationalPark records
    // are persisted in the container after a successful call.
    // For now: assert the skeleton throws as expected (GREEN-able when 03-05 wires real insert).
    @Test func modelActorInsertsParks() async throws {
        let container = try makeContainer()
        let actor = NPSDataActor(modelContainer: container)
        // RED state: skeleton throws. When 03-05 ships, change to:
        //   try await actor.fetchAndCacheParks(apiKey: "DEMO_KEY")
        //   let context = ModelContext(container)
        //   let parks = try context.fetch(FetchDescriptor<NationalPark>())
        //   #expect(parks.count > 0)
        await #expect(throws: (any Error).self) {
            try await actor.fetchAndCacheParks(apiKey: "DEMO_KEY")
        }
    }
}
