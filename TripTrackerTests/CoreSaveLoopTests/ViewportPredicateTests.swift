// TDD RED — filterByViewport(_:minLat:maxLat:minLon:maxLon:) does not exist yet. Wave 2 (SavedPlacesMapView) ships the in-memory helper to make these pass.
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct ViewportPredicateTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
    @Test func nilLatitudeExcludedFromViewport() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Unknown", type: .other, latitude: nil, longitude: nil)
        context.insert(place)
        try context.save()
        let allPlaces = try context.fetch(FetchDescriptor<SavedPlace>())
        let result = filterByViewport(allPlaces, minLat: 37.0, maxLat: 37.6, minLon: -113.2, maxLon: -112.6)
        #expect(result.isEmpty)
    }
    @Test func inBoundsPlaceIncluded() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Zion Narrows", type: .hike, latitude: 37.3, longitude: -112.9)
        context.insert(place)
        try context.save()
        let allPlaces = try context.fetch(FetchDescriptor<SavedPlace>())
        let result = filterByViewport(allPlaces, minLat: 37.0, maxLat: 37.6, minLon: -113.2, maxLon: -112.6)
        #expect(result.count == 1)
        #expect(result.first?.name == "Zion Narrows")
    }
    @Test func outOfBoundsPlaceExcluded() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Grand Canyon", type: .park, latitude: 36.1, longitude: -112.1)
        context.insert(place)
        try context.save()
        let allPlaces = try context.fetch(FetchDescriptor<SavedPlace>())
        let result = filterByViewport(allPlaces, minLat: 37.0, maxLat: 37.6, minLon: -113.2, maxLon: -112.6)
        #expect(result.isEmpty)
    }
}
