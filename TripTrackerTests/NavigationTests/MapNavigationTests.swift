//
//  MapNavigationTests.swift
//  TripTrackerTests
//
//  Tests for the map tab's navigation target selection helper.
//  Covers: selectPlaceForNavigation(_:) — the file-level free function that
//  decouples "user taps a place" from the Map(selection:) binding, preventing
//  a race that would cancel the navigationDestination push.
//
//  Plan 08-01 TDD GREEN — these tests validate the fixed navigation path.
//

import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct MapNavigationTests {

    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - selectPlaceForNavigation

    @Test func selectPlaceForNavigationReturnsTheSamePlace() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion National Park", type: .park, latitude: 37.3, longitude: -112.9)
        context.insert(place)
        try context.save()

        let target = selectPlaceForNavigation(place)

        #expect(target === place, "selectPlaceForNavigation must return the exact same SavedPlace instance")
    }

    @Test func selectPlaceForNavigationPreservesPlaceName() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Bryce Canyon", type: .park, latitude: 37.6, longitude: -112.2)
        context.insert(place)
        try context.save()

        let target = selectPlaceForNavigation(place)

        #expect(target.name == "Bryce Canyon")
    }

    @Test func selectPlaceForNavigationIsIndependentOfMapSelectionBinding() throws {
        // The helper is a pure function — it does not read or write any binding.
        // Calling it with a place does not require a selectedPlace binding to exist,
        // proving that clearing selectedPlace in a separate transaction cannot cancel
        // the result returned by this function.
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Arches", type: .park, latitude: 38.7, longitude: -109.6)
        context.insert(place)
        try context.save()

        // Simulate: selectedPlace is cleared after navigation target is chosen
        var selectedPlace: SavedPlace? = place
        let navigationTarget = selectPlaceForNavigation(place)
        selectedPlace = nil // what happens in .onChange(of: navigationTarget)

        // navigationTarget should be unaffected by the selectedPlace mutation
        #expect(navigationTarget.name == "Arches")
        #expect(selectedPlace == nil)
    }

    @Test func selectPlaceForNavigationWorksForMultipleDistinctPlaces() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let placeA = SavedPlace(name: "Grand Canyon South Rim", type: .park, latitude: 36.1, longitude: -112.1)
        let placeB = SavedPlace(name: "Monument Valley", type: .viewpoint, latitude: 36.9, longitude: -110.1)
        context.insert(placeA)
        context.insert(placeB)
        try context.save()

        let targetA = selectPlaceForNavigation(placeA)
        let targetB = selectPlaceForNavigation(placeB)

        #expect(targetA.name == "Grand Canyon South Rim")
        #expect(targetB.name == "Monument Valley")
        #expect(targetA !== targetB, "Each place must produce a distinct navigation target")
    }
}
