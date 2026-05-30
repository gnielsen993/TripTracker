// TDD RED — references symbols shipped by Plan 02/03; fails until then.
// URLExtractionService does not exist yet. Plan 02 ships
// TripTracker/Services/URLExtractionService.swift to make these pass.
import Testing
import CoreLocation
@testable import TripTracker

@MainActor
struct URLExtractionTests {
    // Tests for URLExtractionService static helpers (nonisolated — no @MainActor hop needed)

    @Test func extractPlaceNameFindsKnownLocation() {
        let result = URLExtractionService.extractPlaceName(
            from: "Beautiful views at Antelope Canyon Arizona"
        )
        #expect(result != nil)
    }

    @Test func classifyConfidenceHighWhenBothHit() {
        let mockResult = PlaceLookupResult(
            name: "Antelope Canyon",
            latitude: 36.86,
            longitude: -111.37,
            locality: "Page",
            region: "AZ",
            country: "US"
        )
        let confidence = URLExtractionService.classifyConfidence(
            taggerFoundEntity: true,
            geocodedResult: mockResult
        )
        #expect(confidence == .high)
    }
}
