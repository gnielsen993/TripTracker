// TDD RED — references symbols shipped by Plan 02/03; fails until then.
// KMZCategoryMapper does not exist yet. Plan 03 ships
// TripTracker/Services/KMZParser.swift (which includes KMZCategoryMapper) to make these pass.
import Testing
@testable import TripTracker

struct KMLCategoryMappingTests {
    // No @MainActor — KMZCategoryMapper is a pure nonisolated helper

    @Test func restaurantStyleUrlMapsToFood() {
        let type = KMZCategoryMapper.map(styleUrl: "#icon-restaurant-red", category: nil)
        #expect(type == .restaurant)
    }

    @Test func unknownStyleUrlDefaultsToActivity() {
        let type = KMZCategoryMapper.map(styleUrl: "#icon-9999-unknown", category: nil)
        #expect(type == .activity)
    }

    @Test func nilInputsDefaultToActivity() {
        let type = KMZCategoryMapper.map(styleUrl: nil, category: nil)
        #expect(type == .activity)
    }
}
