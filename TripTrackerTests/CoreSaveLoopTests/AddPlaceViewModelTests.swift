// TDD RED — AddPlaceViewModel does not exist yet. Wave 1 ships TripTracker/Features/Capture/AddPlaceViewModel.swift to make these pass.
import Testing
import SwiftData
@testable import TripTracker

@MainActor
struct AddPlaceViewModelTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV1.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
    @Test func saveInsertsPlaceIntoContext() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let vm = AddPlaceViewModel(context: context)
        await vm.save(name: "Zion Narrows", type: .hike, latitude: 37.2996, longitude: -112.9480)
        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.count == 1)
        #expect(results.first?.name == "Zion Narrows")
        #expect(results.first?.type == .hike)
    }
    @Test func saveStoresCorrectCoordinates() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let vm = AddPlaceViewModel(context: context)
        await vm.save(name: "Angels Landing", type: .hike, latitude: 37.2690, longitude: -112.9480)
        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.first?.latitude == 37.2690)
        #expect(results.first?.longitude == -112.9480)
    }
}
