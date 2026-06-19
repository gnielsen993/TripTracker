//
//  StatsComputationTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins TRACK-07 stats computation behaviors.
//  References TrackingStats and computeStats(context:) implemented in Plan 03-04.
//  These tests fail to compile until 03-04 ships.
//  Referenced by: 03-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct StatsComputationTests {

    // In-memory container helper — never touches disk or CloudKit
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // TRACK-07: computeStats counts visited places, distinct states, and countries
    @Test func countsVisitedPlacesStatesCountries() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Insert 3 visited places across 2 distinct regions and 1 country
        let place1 = SavedPlace(name: "Zion Narrows", region: "Utah", country: "USA", status: .visited)
        let place2 = SavedPlace(name: "Bryce Canyon", region: "Utah", country: "USA", status: .visited)
        let place3 = SavedPlace(name: "Arches", region: "Colorado", country: "USA", status: .visited)
        // 1 unvisited — must NOT be counted
        let place4 = SavedPlace(name: "Canyonlands", region: "Utah", country: "USA", status: .saved)

        context.insert(place1)
        context.insert(place2)
        context.insert(place3)
        context.insert(place4)
        try context.save()

        // computeStats(context:) returns TrackingStats — implemented in Plan 03-04
        let stats = computeStats(context: context)
        #expect(stats.placesVisited == 3)
        #expect(stats.statesVisited == 2)
        #expect(stats.countriesVisited == 1)
    }

    // TRACK-07: Stats update after marking an additional place visited
    @Test func statsUpdateAfterMarkVisited() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let place1 = SavedPlace(name: "Zion Narrows", region: "Utah", country: "USA", status: .visited)
        let place2 = SavedPlace(name: "Moab", region: "Utah", country: "USA", status: .saved)
        context.insert(place1)
        context.insert(place2)
        try context.save()

        // Initial stats
        let statsBefore = computeStats(context: context)
        #expect(statsBefore.placesVisited == 1)

        // Mark the second place visited
        markVisited(place2, on: Date.now)
        try context.save()

        // Re-compute — count should increment
        let statsAfter = computeStats(context: context)
        #expect(statsAfter.placesVisited == 2)
    }
}
