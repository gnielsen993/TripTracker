//
//  CelebrationTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins milestone detection behavior (Plan 09-01).
//  isMilestoneNewState is a RED stub (returns false) until Plan 09-05 implements it.
//  These tests FAIL intentionally until 09-05 ships. Do not stub the assertions.
//

import Testing
import SwiftData
import MapKit
@testable import TripTracker

@MainActor
struct CelebrationTests {

    // In-memory container helper.
    // CRITICAL: Must use SchemaV4.models (cross-version crash Pitfall 5).
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(
            UUID().uuidString,
            schema: schema,
            isStoredInMemoryOnly: true
        )
        return try ModelContainer(for: schema, configurations: [config])
    }

    // 09-01 (a): isMilestoneNewState returns true when the place's stateCode is NOT
    // in the codesBefore set — i.e., the user just visited a state for the first time.
    // RED: isMilestoneNewState returns false until 09-05.
    @Test func milestoneNewStateReturnsTrueForNewCode() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion Narrows", stateCode: "UT", countryCode: "US")
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let place0 = places[0]

        // Before this save, the user had visited only California
        let codesBefore: Set<String> = ["CA"]
        let result = isMilestoneNewState(place: place0, codesBefore: codesBefore)

        // "UT" is not in {"CA"} → this is a new state
        #expect(result == true)
    }

    // 09-01 (b): isMilestoneNewState returns false when stateCode is already in codesBefore.
    // RED: isMilestoneNewState returns false until 09-05 — this test vacuously passes in RED.
    // It will verify correctness in GREEN (false must come from the real logic, not just the stub).
    @Test func milestoneNewStateReturnsFalseForKnownCode() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Bryce Canyon", stateCode: "UT", countryCode: "US")
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let place0 = places[0]

        // Utah already seen before this save
        let codesBefore: Set<String> = ["CA", "UT"]
        let result = isMilestoneNewState(place: place0, codesBefore: codesBefore)

        // "UT" is in codesBefore → not a new state
        #expect(result == false)
    }

    // 09-01 (c): isMilestoneNewState returns false when stateCode is nil.
    // RED: isMilestoneNewState returns false until 09-05 — this test also vacuously passes in RED.
    @Test func milestoneNewStateReturnsFalseForNilCode() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Unknown Place")
        // stateCode is nil
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let place0 = places[0]

        let codesBefore: Set<String> = ["CA"]
        let result = isMilestoneNewState(place: place0, codesBefore: codesBefore)

        // nil stateCode → cannot be a new state milestone
        #expect(result == false)
    }
}
