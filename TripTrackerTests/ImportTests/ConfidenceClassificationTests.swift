// TDD RED — references symbols shipped by Plan 02/03; fails until then.
// URLExtractionService does not exist yet. Plan 02 ships
// TripTracker/Services/URLExtractionService.swift to make these pass.
import Testing
@testable import TripTracker

struct ConfidenceClassificationTests {
    // No @MainActor needed — classifyConfidence is a nonisolated static function

    @Test func highWhenTaggerAndGeocode() {
        let mockResult = PlaceLookupResult(
            name: "x",
            latitude: 1,
            longitude: 1,
            locality: nil,
            region: nil,
            country: nil
        )
        let c = URLExtractionService.classifyConfidence(
            taggerFoundEntity: true,
            geocodedResult: mockResult
        )
        #expect(c == .high)
    }

    @Test func lowWhenGeocodedButNoTagger() {
        let mockResult = PlaceLookupResult(
            name: "x",
            latitude: 1,
            longitude: 1,
            locality: nil,
            region: nil,
            country: nil
        )
        let c = URLExtractionService.classifyConfidence(
            taggerFoundEntity: false,
            geocodedResult: mockResult
        )
        #expect(c == .low)
    }

    @Test func mediumWhenTaggerButNoGeocode() {
        let c = URLExtractionService.classifyConfidence(
            taggerFoundEntity: true,
            geocodedResult: nil
        )
        #expect(c == .medium)
    }
}
