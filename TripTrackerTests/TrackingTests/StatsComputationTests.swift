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

    // TRACK-07: computeStats counts visited places, distinct states, and countries.
    // 08-02: statesVisited now keys off canonical stateCode (USPS 2-letter), not free-text region.
    //        countriesVisited keys off canonical countryCode (ISO 3166-1 alpha-2).
    @Test func countsVisitedPlacesStatesCountries() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Insert 3 visited places across 2 distinct canonical state codes and 1 country code.
        // region is kept for display (free-text descriptive); stateCode/countryCode drive stats.
        let place1 = SavedPlace(name: "Zion Narrows", region: "Southern Utah", stateCode: "UT", countryCode: "US", status: .visited)
        let place2 = SavedPlace(name: "Bryce Canyon", region: "Southern Utah", stateCode: "UT", countryCode: "US", status: .visited)
        let place3 = SavedPlace(name: "Arches", region: "Eastern Utah", stateCode: "UT", countryCode: "US", status: .visited)
        let place4 = SavedPlace(name: "Rocky Mountain NP", region: "Colorado", stateCode: "CO", countryCode: "US", status: .visited)
        // 1 unvisited — must NOT be counted
        let place5 = SavedPlace(name: "Canyonlands", region: "Southern Utah", stateCode: "UT", countryCode: "US", status: .saved)

        context.insert(place1)
        context.insert(place2)
        context.insert(place3)
        context.insert(place4)
        context.insert(place5)
        try context.save()

        let stats = computeStats(context: context)
        #expect(stats.placesVisited == 4)
        #expect(stats.statesVisited == 2)    // "UT" and "CO" — distinct canonical codes
        #expect(stats.countriesVisited == 1) // "US"
    }

    // TRACK-07: Stats update after marking an additional place visited
    @Test func statsUpdateAfterMarkVisited() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let place1 = SavedPlace(name: "Zion Narrows", stateCode: "UT", countryCode: "US", status: .visited)
        let place2 = SavedPlace(name: "Moab", stateCode: "UT", countryCode: "US", status: .saved)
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
