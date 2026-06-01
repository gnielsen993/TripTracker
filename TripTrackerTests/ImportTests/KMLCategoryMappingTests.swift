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

    @Test func lodgingCategoryMapsToLodging() {
        let type = KMZCategoryMapper.map(styleUrl: nil, category: "lodging")
        #expect(type == .lodging)
    }

    @Test func hikingStyleUrlMapsToHike() {
        let type = KMZCategoryMapper.map(styleUrl: "#icon-hiking", category: nil)
        #expect(type == .hike)
    }

    @Test func trailCategoryMapsToHike() {
        let type = KMZCategoryMapper.map(styleUrl: nil, category: "Hiking Trail")
        #expect(type == .hike)
    }

    @Test func parkCategoryMapsToPark() {
        let type = KMZCategoryMapper.map(styleUrl: nil, category: "park")
        #expect(type == .park)
    }

    @Test func restaurantCategoryMapsToRestaurant() {
        let type = KMZCategoryMapper.map(styleUrl: nil, category: "Restaurant")
        #expect(type == .restaurant)
    }
}
