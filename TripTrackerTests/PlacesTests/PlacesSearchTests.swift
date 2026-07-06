//
//  PlacesSearchTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins place search predicate and group section title behavior (Plan 09-01).
//  placeMatchesSearch and groupSectionTitle are RED stubs until Plan 09-04 implements them.
//  These tests FAIL intentionally until 09-04 ships. Do not stub the assertions.
//

import Testing
import SwiftData
import MapKit
@testable import TripTracker

@MainActor
struct PlacesSearchTests {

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

    // 09-01 (a): placeMatchesSearch matches a name substring case-insensitively.
    // RED: placeMatchesSearch always returns false until 09-04.
    @Test func searchMatchesNameSubstringCaseInsensitive() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion Narrows")
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let place0 = places[0]

        // "zion" (lowercase) should match "Zion Narrows"
        #expect(placeMatchesSearch(place0, query: "zion") == true)
        // "NARROWS" (uppercase) should also match
        #expect(placeMatchesSearch(place0, query: "NARROWS") == true)
    }

    // 09-01 (b): placeMatchesSearch matches a region substring.
    // RED: placeMatchesSearch always returns false until 09-04.
    @Test func searchMatchesRegionSubstring() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Arches NP", region: "Southern Utah")
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let place0 = places[0]

        // "southern" should match the region "Southern Utah"
        #expect(placeMatchesSearch(place0, query: "southern") == true)
    }

    // 09-01 (c): groupSectionTitle for a place with nil stateCode and nil countryCode
    // returns "Unsorted".
    // RED: groupSectionTitle always returns "Unsorted" in stub — so this sub-test
    // accidentally passes in RED. The real test value is (d) below.
    @Test func groupSectionTitleForNilCodesIsUnsorted() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Mystery Place")
        // stateCode and countryCode are nil
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let place0 = places[0]

        let title = groupSectionTitle(for: place0)

        #expect(title == "Unsorted")
    }

    // 09-01 (d): groupSectionTitle for a place with a known stateCode returns the
    // human-readable state name (e.g., stateCode "UT" → "Utah").
    // RED: groupSectionTitle returns "Unsorted" always until 09-04, so this test FAILS.
    @Test func groupSectionTitleForKnownStateCodeReturnsStateName() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion", stateCode: "UT", countryCode: "US")
        context.insert(place)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let place0 = places[0]

        let title = groupSectionTitle(for: place0)

        // "UT" should resolve to "Utah" via RegionCatalog in 09-04
        #expect(title == "Utah")
    }
}
