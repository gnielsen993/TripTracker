//
//  DayTripGenerationTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins PLAN-01 day-trip generation behavior.
//  These tests assert against the DefaultPlannerEngine contract (Plan 05-02).
//  They FAIL until Plan 05-02 ships DefaultPlannerEngine.
//  DO NOT stub the assertions away — RED is intentional.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
import CoreLocation
@testable import TripTracker

@MainActor
struct DayTripGenerationTests {

    // In-memory container helper — CRITICAL: must use SchemaV4.models (Pitfall 5)
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // PLAN-01, D-02: generateDayTrip caps the result at 4–5 stops even when more are nearby.
    // RED: DefaultPlannerEngine ships in Plan 05-02.
    @Test func generateDayTripCapsAtFiveStops() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Create 10 places all near Zion (origin)
        let origin = CLLocationCoordinate2D(latitude: 37.2, longitude: -113.0)
        var ids: [PersistentIdentifier] = []
        for i in 0..<10 {
            let place = SavedPlace(
                name: "Place \(i)",
                latitude: 37.2 + Double(i) * 0.05,
                longitude: -113.0 + Double(i) * 0.02
            )
            context.insert(place)
            ids.append(place.persistentModelID)
        }
        try context.save()

        let engine = DefaultPlannerEngine()
        let result = try await engine.generateDayTrip(from: ids, startingAt: origin)

        #expect(result.count <= 5, "Day trip should cap at 5 stops, got \(result.count)")
        #expect(result.count >= 1, "Day trip should include at least 1 stop")
    }

    // PLAN-01, D-01: generateDayTrip excludes places with nil coordinates.
    // RED: DefaultPlannerEngine ships in Plan 05-02.
    @Test func generateDayTripExcludesNilCoordinatePlaces() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let origin = CLLocationCoordinate2D(latitude: 37.2, longitude: -113.0)

        // One place with valid coordinates
        let validPlace = SavedPlace(
            name: "Valid Place",
            latitude: 37.2,
            longitude: -113.0
        )
        context.insert(validPlace)

        // One place without coordinates (nil lat/lon)
        let nilCoordPlace = SavedPlace(name: "No Coord Place")
        // latitude and longitude remain nil (default)
        context.insert(nilCoordPlace)

        try context.save()

        let ids = [validPlace.persistentModelID, nilCoordPlace.persistentModelID]
        let engine = DefaultPlannerEngine()
        let result = try await engine.generateDayTrip(from: ids, startingAt: origin)

        // Result must not include the nil-coordinate place
        #expect(!result.contains(nilCoordPlace.persistentModelID),
                "Nil-coordinate place must be excluded from day trip")
        #expect(result.contains(validPlace.persistentModelID),
                "Valid-coordinate place should be included")
    }

    // PLAN-01, D-01: generateDayTrip orders stops by nearest-neighbor from origin.
    // RED: DefaultPlannerEngine ships in Plan 05-02.
    @Test func generateDayTripOrdersStopsNearestNeighborFromOrigin() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let origin = CLLocationCoordinate2D(latitude: 37.0, longitude: -113.0)

        // Create 3 places at increasing distances from origin
        let nearPlace = SavedPlace(name: "Near", latitude: 37.1, longitude: -113.0)    // ~11 km
        let midPlace = SavedPlace(name: "Mid", latitude: 37.3, longitude: -113.0)      // ~33 km
        let farPlace = SavedPlace(name: "Far", latitude: 37.6, longitude: -113.0)      // ~66 km

        context.insert(nearPlace)
        context.insert(midPlace)
        context.insert(farPlace)
        try context.save()

        let ids = [farPlace.persistentModelID, midPlace.persistentModelID, nearPlace.persistentModelID]
        let engine = DefaultPlannerEngine()
        let result = try await engine.generateDayTrip(from: ids, startingAt: origin)

        guard result.count >= 2 else {
            Issue.record("Expected at least 2 stops in result, got \(result.count)")
            return
        }

        // First stop should be the nearest to origin
        #expect(result[0] == nearPlace.persistentModelID,
                "First stop should be the nearest place from origin")
    }
}
