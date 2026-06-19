//
//  ItineraryEditingTests.swift
//  TripTrackerTests
//
//  TDD GREEN phase — sortIndex reorder logic is a pure in-memory array operation.
//  Tests pass immediately once SchemaV4 ships (Plan 05-01 Task 1).
//  PLAN-04: User can manually reorder stops; sortIndex preserves order across saves.
//  Referenced by: 05-01 PLAN.md Task 3
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct ItineraryEditingTests {

    // In-memory container helper — CRITICAL: must use SchemaV4.models (Pitfall 5)
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // After reordering an array of ItineraryItems and reassigning sortIndex,
    // the new sort order should be persisted and fetchable in the correct sequence.
    // This covers PLAN-04 drag-reorder behavior.
    @Test func reorderingAndReassigningSortIndexPreservesOrder() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        plan.title = "Reorder Test Trip"
        context.insert(plan)

        // Create 4 items with initial sort order: A=0, B=1, C=2, D=3
        let labels = ["A", "B", "C", "D"]
        var items: [ItineraryItem] = []
        for (index, label) in labels.enumerated() {
            let item = ItineraryItem()
            item.sortIndex = index
            item.dayLabel = label
            item.dayNumber = 1
            context.insert(item)
            item.plan = plan
            items.append(item)
        }
        try context.save()

        // Simulate moving B (index 1) to the end: new order = A, C, D, B
        var reordered = items
        let moved = reordered.remove(at: 1)  // remove B
        reordered.append(moved)              // append B at end

        // Reassign sortIndex based on new position
        for (newIndex, item) in reordered.enumerated() {
            item.sortIndex = newIndex
        }
        try context.save()

        // Fetch and verify order via orderedItems
        let plans = try context.fetch(FetchDescriptor<TripPlan>())
        let fetchedPlan = try #require(plans.first)
        let ordered = fetchedPlan.orderedItems

        #expect(ordered.count == 4, "Expected 4 items after reorder")
        #expect(ordered[0].dayLabel == "A", "First should be A, got \(ordered[0].dayLabel)")
        #expect(ordered[1].dayLabel == "C", "Second should be C, got \(ordered[1].dayLabel)")
        #expect(ordered[2].dayLabel == "D", "Third should be D, got \(ordered[2].dayLabel)")
        #expect(ordered[3].dayLabel == "B", "Fourth should be B, got \(ordered[3].dayLabel)")
    }

    // sortIndex values must be strictly ascending after reassignment
    @Test func sortIndexValuesAreStrictlyAscendingAfterReassignment() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let plan = TripPlan()
        context.insert(plan)

        var items: [ItineraryItem] = []
        for i in 0..<5 {
            let item = ItineraryItem()
            item.sortIndex = i
            context.insert(item)
            item.plan = plan
            items.append(item)
        }
        try context.save()

        // Shuffle and reassign
        let shuffled = items.shuffled()
        for (newIndex, item) in shuffled.enumerated() {
            item.sortIndex = newIndex
        }
        try context.save()

        // Verify ascending sortIndex
        let plans = try context.fetch(FetchDescriptor<TripPlan>())
        let fetchedPlan = try #require(plans.first)
        let ordered = fetchedPlan.orderedItems
        let sortIndices = ordered.map { $0.sortIndex }
        for i in 1..<sortIndices.count {
            #expect(sortIndices[i] > sortIndices[i - 1],
                    "sortIndex must be strictly ascending: \(sortIndices)")
        }
    }
}
