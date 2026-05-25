// GREEN at Wave 0 — SavedPlace exists. These tests validate the SwiftData persistence contract that PlaceDetailView depends on.
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct PlaceDetailTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
    @Test func inlineEditPersistsToContext() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "Original", type: .hike)
        context.insert(place)
        try context.save()
        place.name = "Updated"
        try context.save()
        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.first?.name == "Updated")
    }
    @Test func deleteRemovesFromContext() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let place = SavedPlace(name: "To Delete", type: .park)
        context.insert(place)
        try context.save()
        context.delete(place)
        try context.save()
        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.isEmpty)
    }
}
