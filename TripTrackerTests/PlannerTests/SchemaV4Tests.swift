//
//  SchemaV4Tests.swift
//  TripTrackerTests
//
//  TDD GREEN phase — SchemaV4 TripPlan + ItineraryItem models ship in Plan 05-01 (Task 1).
//  Round-trip, cascade delete, and orderedItems tests pass immediately.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct SchemaV4Tests {

    // In-memory container helper — never touches disk or CloudKit.
    // CRITICAL: Must use SchemaV4.models to match types fetched here (Pitfall 5).
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // SchemaV4 version identifier must be 4.0.0
    @Test func versionIdentifierIsFour() {
        #expect(SchemaV4.versionIdentifier == Schema.Version(4, 0, 0))
    }

    // SchemaV4 models array must contain exactly 6 types
    @Test func modelsArrayContainsSixTypes() {
        #expect(SchemaV4.models.count == 6,
                "Expected 6 model types (4 frozen + TripPlan + ItineraryItem), got \(SchemaV4.models.count)")
    }

    // Container must init without migrationPlan: (plan-less additive migration)
    @Test func containerInitsWithoutMigrationPlan() throws {
        _ = try makeContainer()
    }

    // MARK: - TripPlan Round-Trip

    @Test func tripPlanRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        plan.title = "Southern Utah Weekend"
        plan.regionName = "Southern Utah"
        context.insert(plan)
        try context.save()

        let results = try context.fetch(FetchDescriptor<TripPlan>())
        #expect(results.count == 1, "Expected 1 TripPlan, got \(results.count)")
        #expect(results.first?.title == "Southern Utah Weekend")
        #expect(results.first?.regionName == "Southern Utah")
        #expect(results.first?.isCompleted == false)
    }

    // MARK: - ItineraryItem Round-Trip

    @Test func itineraryItemRoundTrip() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        plan.title = "Day Trip"
        context.insert(plan)

        let item = ItineraryItem()
        item.sortIndex = 0
        item.dayNumber = 1
        item.dayLabel = "Day 1"
        item.savedPlaceID = UUID()
        item.estimatedDriveTimeSeconds = 3600
        context.insert(item)
        item.plan = plan
        try context.save()

        let results = try context.fetch(FetchDescriptor<ItineraryItem>())
        #expect(results.count == 1)
        #expect(results.first?.dayLabel == "Day 1")
        #expect(results.first?.estimatedDriveTimeSeconds == 3600)
    }

    // MARK: - orderedItems Sort Order

    @Test func tripPlanOrderedItemsReturnsSortIndexAscending() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        plan.title = "Multi-stop Trip"
        context.insert(plan)

        // Insert 3 items with intentionally shuffled sortIndex values
        let item1 = ItineraryItem()
        item1.sortIndex = 2
        item1.dayLabel = "Third"
        context.insert(item1)
        item1.plan = plan

        let item2 = ItineraryItem()
        item2.sortIndex = 0
        item2.dayLabel = "First"
        context.insert(item2)
        item2.plan = plan

        let item3 = ItineraryItem()
        item3.sortIndex = 1
        item3.dayLabel = "Second"
        context.insert(item3)
        item3.plan = plan

        try context.save()

        let plans = try context.fetch(FetchDescriptor<TripPlan>())
        let fetchedPlan = try #require(plans.first)
        let ordered = fetchedPlan.orderedItems
        #expect(ordered.count == 3, "Expected 3 items, got \(ordered.count)")
        #expect(ordered[0].dayLabel == "First", "First item should have dayLabel 'First'")
        #expect(ordered[1].dayLabel == "Second", "Second item should have dayLabel 'Second'")
        #expect(ordered[2].dayLabel == "Third", "Third item should have dayLabel 'Third'")
    }

    // MARK: - Cascade Delete

    @Test func cascadeDeleteRemovesItineraryItems() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        plan.title = "Trip to Delete"
        context.insert(plan)

        for i in 0..<3 {
            let item = ItineraryItem()
            item.sortIndex = i
            context.insert(item)
            item.plan = plan
        }
        try context.save()

        // Verify items exist
        let initialItems = try context.fetch(FetchDescriptor<ItineraryItem>())
        #expect(initialItems.count == 3, "Expected 3 items before deletion")

        // Delete the plan — cascade should remove all items
        context.delete(plan)
        try context.save()

        let remainingItems = try context.fetch(FetchDescriptor<ItineraryItem>())
        #expect(remainingItems.isEmpty, "Expected 0 items after cascade delete of TripPlan")

        let remainingPlans = try context.fetch(FetchDescriptor<TripPlan>())
        #expect(remainingPlans.isEmpty, "Expected 0 TripPlans after deletion")
    }
}
