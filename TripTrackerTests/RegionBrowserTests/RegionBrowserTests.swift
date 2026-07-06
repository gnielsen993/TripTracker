//
//  RegionBrowserTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins region chip derivation behavior (Plan 09-01).
//  deriveChips is a RED stub (returns []) until Plan 09-02 implements the real algorithm.
//  These tests FAIL intentionally until 09-02 ships. Do not stub the assertions.
//

import Testing
import SwiftData
import MapKit
@testable import TripTracker

@MainActor
struct RegionBrowserTests {

    // In-memory container helper.
    // CRITICAL: Must use SchemaV4.models to match types fetched in tests (cross-version crash Pitfall 5).
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(
            UUID().uuidString,
            schema: schema,
            isStoredInMemoryOnly: true
        )
        return try ModelContainer(for: schema, configurations: [config])
    }

    // 09-01 (a): deriveChips returns a chip with displayName "Utah" and stateCode "UT"
    // for a place whose stateCode is "UT".
    // RED: deriveChips returns [] until 09-02.
    @Test func deriveChipsReturnsUtahChipForUTPlace() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion Narrows", stateCode: "UT", countryCode: "US")
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())

        let chips = deriveChips(from: places)

        #expect(chips.count == 1)
        #expect(chips.first?.stateCode == "UT")
        // displayName for "UT" should resolve to "Utah" via RegionCatalog
        #expect(chips.first?.displayName == "Utah")
    }

    // 09-01 (b): deriveChips excludes places where stateCode AND countryCode are both nil/empty.
    // RED: deriveChips returns [] until 09-02.
    @Test func deriveChipsExcludesNilCodePlace() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // This place has no geographic code — should produce no chip
        let nilPlace = SavedPlace(name: "Mystery Place")
        // stateCode and countryCode are nil by default
        context.insert(nilPlace)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())

        let chips = deriveChips(from: places)

        // A place with nil stateCode AND nil countryCode must not produce a chip
        #expect(chips.isEmpty)
    }

    // 09-01 (c): Two places with the same stateCode produce exactly ONE chip.
    // RED: deriveChips returns [] until 09-02 (isEmpty assertion would vacuously pass,
    // but the count == 1 check is what matters for GREEN).
    @Test func deriveChipsDeduplicesSameStateCode() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let p1 = SavedPlace(name: "Zion Narrows", stateCode: "UT", countryCode: "US")
        let p2 = SavedPlace(name: "Bryce Canyon", stateCode: "UT", countryCode: "US")
        context.insert(p1)
        context.insert(p2)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())

        let chips = deriveChips(from: places)

        // Two UT places → one chip
        #expect(chips.count == 1)
    }

    // 09-01 (d): CanonicalRegion equality is code-keyed: same codes → equal, different codes → not equal.
    @Test func canonicalRegionEqualityIsCodeKeyed() {
        let utah1 = CanonicalRegion(displayName: "Utah", stateCode: "UT", countryCode: "US")
        let utah2 = CanonicalRegion(displayName: "Utah", stateCode: "UT", countryCode: "US")
        let nevada = CanonicalRegion(displayName: "Nevada", stateCode: "NV", countryCode: "US")

        #expect(utah1 == utah2)
        #expect(utah1 != nevada)
    }
}
