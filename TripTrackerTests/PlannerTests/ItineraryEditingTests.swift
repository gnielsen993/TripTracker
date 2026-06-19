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

    // MARK: - Multi-Day DraftItinerary editing (PLAN-04 / BLOCKER 2)
    // These tests exercise ItineraryDraftViewModel directly on in-memory DraftItinerary.

    private func makeMultiDayDraft() -> DraftItinerary {
        // 3-day draft: 2 stops per day, sortIndex pre-assigned globally.
        // Day 1: sortIndex 0,1  Day 2: sortIndex 2,3  Day 3: sortIndex 4,5
        let stops: [DraftStop] = [
            DraftStop(placeID: UUID(), name: "D1-Stop1", coordinate: nil, driveTimeSeconds: 300, dayNumber: 1, dayLabel: "Day 1", sortIndex: 0),
            DraftStop(placeID: UUID(), name: "D1-Stop2", coordinate: nil, driveTimeSeconds: 300, dayNumber: 1, dayLabel: "Day 1", sortIndex: 1),
            DraftStop(placeID: UUID(), name: "D2-Stop1", coordinate: nil, driveTimeSeconds: 300, dayNumber: 2, dayLabel: "Day 2", sortIndex: 2),
            DraftStop(placeID: UUID(), name: "D2-Stop2", coordinate: nil, driveTimeSeconds: 300, dayNumber: 2, dayLabel: "Day 2", sortIndex: 3),
            DraftStop(placeID: UUID(), name: "D3-Stop1", coordinate: nil, driveTimeSeconds: 300, dayNumber: 3, dayLabel: "Day 3", sortIndex: 4),
            DraftStop(placeID: UUID(), name: "D3-Stop2", coordinate: nil, driveTimeSeconds: 300, dayNumber: 3, dayLabel: "Day 3", sortIndex: 5),
        ]
        return DraftItinerary(title: "Test Multi-Day Trip", stops: stops)
    }

    // Moving a stop within day 2 leaves day 1 and day 3 stops' relative order
    // and dayNumber unchanged, and their sortIndex sub-ranges stay contiguous and unchanged.
    @Test func multiDayMove_day2ReorderLeavesDayOneAndThreeIntact() {
        let vm = ItineraryDraftViewModel(draft: makeMultiDayDraft())

        // Move Day2-Stop1 (index 0 within day 2) to position 1 (after Day2-Stop2)
        vm.moveStop(for: 2, from: IndexSet(integer: 0), to: 2)

        // Day 1 stops must still be named D1-Stop1 and D1-Stop2 in original order
        let day1 = vm.stops(for: 1)
        #expect(day1.count == 2, "Day 1 should still have 2 stops")
        #expect(day1[0].name == "D1-Stop1", "Day 1 first stop unchanged")
        #expect(day1[1].name == "D1-Stop2", "Day 1 second stop unchanged")

        // Day 3 stops must still be D3-Stop1 and D3-Stop2 in original order
        let day3 = vm.stops(for: 3)
        #expect(day3.count == 2, "Day 3 should still have 2 stops")
        #expect(day3[0].name == "D3-Stop1", "Day 3 first stop unchanged")
        #expect(day3[1].name == "D3-Stop2", "Day 3 second stop unchanged")

        // Day 2 should have been reordered: D2-Stop2, D2-Stop1
        let day2 = vm.stops(for: 2)
        #expect(day2.count == 2, "Day 2 should still have 2 stops")
        #expect(day2[0].name == "D2-Stop2", "Day 2 first stop should now be D2-Stop2")
        #expect(day2[1].name == "D2-Stop1", "Day 2 second stop should now be D2-Stop1")
    }

    // After a multi-day move, global sortIndex is 0..n-1 with no gaps or duplicates,
    // and day order is preserved: all day-1 sortIndexes < all day-2's < all day-3's.
    @Test func multiDayMove_sortIndexIsContiguousAndPreservesDayOrder() {
        let vm = ItineraryDraftViewModel(draft: makeMultiDayDraft())

        // Move Day2-Stop1 to position 1 within day 2
        vm.moveStop(for: 2, from: IndexSet(integer: 0), to: 2)

        let allSortIndexes = vm.draft.stops.map { $0.sortIndex }.sorted()
        // Must be 0..<6 with no gaps
        #expect(allSortIndexes == Array(0..<6), "sortIndex must be 0..<6 with no gaps; got \(allSortIndexes)")

        // Day ordering: max(day1.sortIndex) < min(day2.sortIndex)
        let day1Indexes = vm.stops(for: 1).map { $0.sortIndex }
        let day2Indexes = vm.stops(for: 2).map { $0.sortIndex }
        let day3Indexes = vm.stops(for: 3).map { $0.sortIndex }

        #expect((day1Indexes.max() ?? -1) < (day2Indexes.min() ?? Int.max),
                "All day-1 sortIndexes must be less than all day-2 sortIndexes")
        #expect((day2Indexes.max() ?? -1) < (day3Indexes.min() ?? Int.max),
                "All day-2 sortIndexes must be less than all day-3 sortIndexes")

        // Each day's own indexes are contiguous
        #expect(day1Indexes.sorted() == Array(day1Indexes.min()!...day1Indexes.max()!),
                "Day 1 sortIndexes must be contiguous")
        #expect(day2Indexes.sorted() == Array(day2Indexes.min()!...day2Indexes.max()!),
                "Day 2 sortIndexes must be contiguous")
        #expect(day3Indexes.sorted() == Array(day3Indexes.min()!...day3Indexes.max()!),
                "Day 3 sortIndexes must be contiguous")
    }

    // deleteStop(for:dayNumber:at:) removes the correct day-local stop and
    // leaves all stops from other days intact.
    @Test func multiDayDelete_deletingDay2Index0LeavesOtherDaysIntact() {
        let vm = ItineraryDraftViewModel(draft: makeMultiDayDraft())

        // Delete index 0 of day 2 (D2-Stop1)
        vm.deleteStop(for: 2, at: IndexSet(integer: 0))

        // Day 2 should have one fewer stop and D2-Stop1 should be gone
        let day2 = vm.stops(for: 2)
        #expect(day2.count == 1, "Day 2 should now have 1 stop; got \(day2.count)")
        #expect(day2[0].name == "D2-Stop2", "Remaining day-2 stop should be D2-Stop2")

        // Day 1 and day 3 should be unchanged
        #expect(vm.stops(for: 1).count == 2, "Day 1 stop count must be unchanged")
        #expect(vm.stops(for: 3).count == 2, "Day 3 stop count must be unchanged")
    }
}
