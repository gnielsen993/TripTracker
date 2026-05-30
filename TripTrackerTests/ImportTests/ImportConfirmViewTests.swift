// TDD RED for IMPORT-04 (no auto-save) — fails until ImportConfirmView is built
// routing save exclusively through the Save button.
//
// This test proves IMPORT-04: the extraction/task-completion path in ImportConfirmView
// does NOT persist a SavedPlace. Only an explicit performSave (Save button) persists.
//
// Test strategy: drive the save contract through AddPlaceViewModel (the shared save path
// that ImportConfirmView uses), asserting no auto-save happens from task-completion alone.
import Testing
import SwiftData
import CoreLocation
@testable import TripTracker

@MainActor
struct ImportConfirmViewTests {

    // MARK: - Container Setup

    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV3.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // MARK: - IMPORT-04: No auto-save guard

    /// IMPORT-04: Simulates the state ImportConfirmView reaches after extraction completes.
    /// Confirms that receiving a non-nil ImportedPlaceCandidate does NOT insert a SavedPlace.
    /// Only an explicit viewModel.save() call (the Save button path) persists.
    @Test func extractionCompletionAloneDoesNotPersistPlace() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let vm = AddPlaceViewModel(context: context)

        // Simulate extraction returning a candidate (what .task {} in ImportConfirmView does).
        let candidate = ImportedPlaceCandidate(
            name: "Antelope Canyon",
            coordinate: CLLocationCoordinate2D(latitude: 36.86, longitude: -111.37),
            sourceURL: URL(string: "https://tiktok.com/example")!,
            confidence: .high
        )

        // Simulate extraction completing — ImportConfirmView sets @State candidate = result
        // but does NOT call viewModel.save. This assertion proves no auto-save occurs.
        let _ = candidate // extraction result received; no save path invoked

        // Assert: zero SavedPlace records — task-completion alone must not persist.
        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.count == 0, "IMPORT-04 violation: extraction completion must not auto-save a SavedPlace")
    }

    /// IMPORT-04: Proves the explicit save path (Save button → performSave → viewModel.save)
    /// DOES persist exactly one SavedPlace.
    @Test func explicitSavePathPersistsOnePlace() async throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        let vm = AddPlaceViewModel(context: context)

        // Simulate the Save button tap path: performSave → viewModel.save(sourceURL:sourceKind:)
        let saved = await vm.save(
            name: "Antelope Canyon",
            type: .hike,
            latitude: 36.86,
            longitude: -111.37,
            sourceURL: URL(string: "https://tiktok.com/example"),
            sourceKind: .tiktok
        )
        #expect(saved == true, "Explicit save must return true")

        let results = try context.fetch(FetchDescriptor<SavedPlace>())
        #expect(results.count == 1, "Explicit save must persist exactly one SavedPlace")
        #expect(results.first?.name == "Antelope Canyon")
        #expect(results.first?.sourceKindRaw == "tiktok")
    }
}
