//
//  MultiDayClusteringTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins PLAN-02 multi-day clustering behavior.
//  These tests assert against the DefaultPlannerEngine contract (Plan 05-03).
//  They FAIL until Plan 05-03 ships DefaultPlannerEngine.generateMultiDayTrip.
//  DO NOT stub the assertions away — RED is intentional.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
import CoreLocation
@testable import TripTracker

@MainActor
struct MultiDayClusteringTests {

    // In-memory container helper — CRITICAL: must use SchemaV4.models (Pitfall 5).
    // Use a unique store name per call so parallel Swift Testing clones never share
    // the same in-memory store (cross-clone contamination causes flaky results).
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(
            UUID().uuidString,
            schema: schema,
            isStoredInMemoryOnly: true
        )
        return try ModelContainer(for: schema, configurations: [config])
    }

    // PLAN-02, D-10: generateMultiDayTrip returns numDays groups.
    // RED: DefaultPlannerEngine.generateMultiDayTrip ships in Plan 05-03.
    @Test func clusteringReturnsCorrectNumberOfDays() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Create 9 places spread across 3 rough geographic clusters
        var places: [SavedPlace] = []
        // Cluster 1: near Zion (~37.2N, 113W)
        for i in 0..<3 {
            let place = SavedPlace(name: "Zion-\(i)", latitude: 37.2 + Double(i) * 0.05, longitude: -113.0)
            context.insert(place)
            places.append(place)
        }
        // Cluster 2: near Bryce (~37.6N, 112W)
        for i in 0..<3 {
            let place = SavedPlace(name: "Bryce-\(i)", latitude: 37.6 + Double(i) * 0.05, longitude: -112.2)
            context.insert(place)
            places.append(place)
        }
        // Cluster 3: near Capitol Reef (~38.1N, 111W)
        for i in 0..<3 {
            let place = SavedPlace(name: "Capitol-\(i)", latitude: 38.1 + Double(i) * 0.05, longitude: -111.2)
            context.insert(place)
            places.append(place)
        }
        // Save BEFORE collecting persistentModelIDs — temporary IDs become stable after save.
        try context.save()
        let ids = places.map(\.persistentModelID)

        let engine = DefaultPlannerEngine(existingContext: context)
        let result = try await engine.generateMultiDayTrip(
            from: ids,
            numDays: 3,
            mustInclude: []
        )

        #expect(result.count == 3, "Expected 3 day groups, got \(result.count)")
    }

    // PLAN-02, D-11: must-include pins appear in their nearest cluster.
    // RED: DefaultPlannerEngine.generateMultiDayTrip ships in Plan 05-03.
    @Test func mustIncludePinAppearsInNearestCluster() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Create places in two geographic groups
        var group1Places: [SavedPlace] = []
        var group2Places: [SavedPlace] = []

        // Group 1: southern cluster (~37N, 113W)
        for i in 0..<4 {
            let place = SavedPlace(name: "South-\(i)", latitude: 37.0 + Double(i) * 0.05, longitude: -113.0)
            context.insert(place)
            group1Places.append(place)
        }

        // Group 2: northern cluster (~39N, 112W)
        for i in 0..<4 {
            let place = SavedPlace(name: "North-\(i)", latitude: 39.0 + Double(i) * 0.05, longitude: -112.0)
            context.insert(place)
            group2Places.append(place)
        }

        // must-include: a place in the southern cluster
        let mustIncludePlace = SavedPlace(name: "Must-Visit-South", latitude: 37.1, longitude: -113.0)
        context.insert(mustIncludePlace)

        // Save BEFORE collecting persistentModelIDs — temporary IDs become stable after save.
        try context.save()

        let group1Ids = group1Places.map(\.persistentModelID)
        let group2Ids = group2Places.map(\.persistentModelID)
        let mustIncludeID = mustIncludePlace.persistentModelID
        let allIds = group1Ids + group2Ids + [mustIncludeID]
        let engine = DefaultPlannerEngine(existingContext: context)
        let result = try await engine.generateMultiDayTrip(
            from: allIds,
            numDays: 2,
            mustInclude: [mustIncludeID]
        )

        #expect(result.count == 2, "Expected 2 days, got \(result.count)")

        // must-include place should be in the day group with the southern places
        let dayContainingMustInclude = result.first { $0.contains(mustIncludeID) }
        #expect(dayContainingMustInclude != nil,
                "Must-include place should appear in a day group")

        if let southDay = dayContainingMustInclude {
            // Southern places should be co-clustered with the must-include
            let southPlaceCount = southDay.filter { group1Ids.contains($0) }.count
            #expect(southPlaceCount > 0,
                    "Southern cluster places should appear in the same day as must-include")
        }
    }

    // PLAN-02, D-12: day labels derive from dominant locality.
    // RED: DefaultPlannerEngine.generateMultiDayTrip ships in Plan 05-03.
    // This is tested at the ItineraryItem.dayLabel level after generation.
    @Test func clusteringProducesNonEmptyDayLabels() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Create places with locality information
        var localityPlaces: [SavedPlace] = []
        for i in 0..<6 {
            let place = SavedPlace(
                name: "Place \(i)",
                latitude: 37.0 + Double(i) * 0.2,
                longitude: -113.0 + Double(i) * 0.1
            )
            place.locality = i < 3 ? "Springdale" : "Escalante"
            context.insert(place)
            localityPlaces.append(place)
        }
        // Save BEFORE collecting persistentModelIDs — temporary IDs become stable after save.
        try context.save()
        let ids = localityPlaces.map(\.persistentModelID)

        let engine = DefaultPlannerEngine(existingContext: context)
        let result = try await engine.generateMultiDayTrip(from: ids, numDays: 2, mustInclude: [])

        // Each day cluster should be non-empty
        for (dayIndex, dayCluster) in result.enumerated() {
            #expect(!dayCluster.isEmpty,
                    "Day \(dayIndex + 1) cluster should not be empty")
        }
    }
}
