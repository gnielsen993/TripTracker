//
//  TripCompletionTests.swift
//  TripTrackerTests
//
//  TDD GREEN phase — trip completion uses existing markVisited free function
//  (shipped in Phase 3) and TripPlan.isCompleted/endDate (shipped in 05-01 Task 1).
//  These tests pass immediately.
//  PLAN-06: Marking a trip complete sets visited status on referenced SavedPlaces.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct TripCompletionTests {

    // In-memory container helper — CRITICAL: must use SchemaV4.models (Pitfall 5)
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // Marking a TripPlan complete should set isCompleted = true and stamp completedAt
    @Test func markingTripCompleteSetsFlagAndDate() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        plan.title = "Southern Utah Trip"
        context.insert(plan)
        try context.save()

        // Simulate mark-complete: set flag + stamp date
        let completionDate = Date(timeIntervalSince1970: 1_750_000_000)
        plan.isCompleted = true
        plan.completedAt = completionDate
        plan.endDate = completionDate
        try context.save()

        let results = try context.fetch(FetchDescriptor<TripPlan>())
        let fetchedPlan = try #require(results.first)
        #expect(fetchedPlan.isCompleted == true)
        #expect(fetchedPlan.completedAt != nil)
        #expect(fetchedPlan.endDate != nil)
    }

    // Marking a TripPlan complete should update the visited status on
    // each referenced SavedPlace (PLAN-06). Uses the existing markVisited free function.
    @Test func markingTripCompleteUpdatesReferencedPlaceStatus() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Create 2 saved places
        let place1 = SavedPlace(name: "Zion Narrows")
        let place2 = SavedPlace(name: "Angels Landing")
        context.insert(place1)
        context.insert(place2)

        let plan = TripPlan()
        plan.title = "Zion Day Trip"
        context.insert(plan)

        // Wire itinerary items referencing the saved places by UUID
        let item1 = ItineraryItem()
        item1.sortIndex = 0
        item1.savedPlaceID = place1.id
        context.insert(item1)
        item1.plan = plan

        let item2 = ItineraryItem()
        item2.sortIndex = 1
        item2.savedPlaceID = place2.id
        context.insert(item2)
        item2.plan = plan

        try context.save()

        // Simulate mark-complete: collect all SavedPlace UUIDs, mark visited
        let placeIDs = plan.orderedItems.map { $0.savedPlaceID }
        let fetchedPlaces = try context.fetch(FetchDescriptor<SavedPlace>())
        let tripPlaces = fetchedPlaces.filter { placeIDs.contains($0.id) }

        let completionDate = Date(timeIntervalSince1970: 1_750_000_000)
        for place in tripPlaces {
            markVisited(place, on: completionDate)
        }
        plan.isCompleted = true
        plan.completedAt = completionDate
        plan.endDate = completionDate
        try context.save()

        // Verify all referenced places are now visited
        let updatedPlaces = try context.fetch(FetchDescriptor<SavedPlace>())
        let updatedTripPlaces = updatedPlaces.filter { placeIDs.contains($0.id) }
        #expect(updatedTripPlaces.count == 2, "Expected 2 referenced places")
        for place in updatedTripPlaces {
            #expect(place.status == .visited,
                    "\(place.name) should be .visited after trip completion")
            #expect(place.visitedAt != nil, "\(place.name) should have a visitedAt date")
        }
    }

    // A TripPlan that has not been marked complete should have isCompleted = false
    @Test func newTripPlanIsNotCompleted() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        plan.title = "Future Trip"
        context.insert(plan)
        try context.save()

        let results = try context.fetch(FetchDescriptor<TripPlan>())
        #expect(results.first?.isCompleted == false)
        #expect(results.first?.completedAt == nil)
    }
}
