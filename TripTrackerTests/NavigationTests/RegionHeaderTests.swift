// TDD RED — regionLabel(for:visibleRegion:) returns nil (stub). Plan 07-01 implements the real
// algorithm and makes these assertions pass (GREEN).
import Testing
import SwiftData
import MapKit
@testable import TripTracker

@MainActor
struct RegionHeaderTests {
    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    @Test func regionLabelReturnsNilWithNoPlaces() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // Insert nothing — empty array
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.3, longitude: -112.9),
            span: MKCoordinateSpan(latitudeDelta: 2.0, longitudeDelta: 2.0)
        )
        let result = regionLabel(for: places, visibleRegion: region)
        #expect(result == nil)
    }

    @Test func regionLabelReturnsNilForEmptyViewport() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // All pins are outside the bounding box
        let p1 = SavedPlace(name: "Grand Canyon", type: .park, latitude: 36.1, longitude: -112.1)
        p1.region = "Arizona"
        let p2 = SavedPlace(name: "Bryce Canyon", type: .park, latitude: 37.6, longitude: -112.2)
        p2.region = "Utah"
        context.insert(p1)
        context.insert(p2)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        // Visible region does NOT cover either pin
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 45.0, longitude: -100.0),
            span: MKCoordinateSpan(latitudeDelta: 1.0, longitudeDelta: 1.0)
        )
        let result = regionLabel(for: places, visibleRegion: region)
        #expect(result == nil)
    }

    @Test func regionLabelReturnsMajorityRegionAndCount() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // 3 Utah pins + 1 Colorado pin — Utah is majority (3/4 > 50%)
        let p1 = SavedPlace(name: "Zion", type: .park, latitude: 37.3, longitude: -112.9)
        p1.region = "Utah"
        let p2 = SavedPlace(name: "Bryce", type: .park, latitude: 37.6, longitude: -112.2)
        p2.region = "Utah"
        let p3 = SavedPlace(name: "Arches", type: .park, latitude: 38.7, longitude: -109.6)
        p3.region = "Utah"
        let p4 = SavedPlace(name: "Mesa Verde", type: .park, latitude: 37.2, longitude: -108.5)
        p4.region = "Colorado"
        context.insert(p1)
        context.insert(p2)
        context.insert(p3)
        context.insert(p4)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        // Wide bounding box that covers all 4 pins
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 38.0, longitude: -111.0),
            span: MKCoordinateSpan(latitudeDelta: 4.0, longitudeDelta: 6.0)
        )
        let result = regionLabel(for: places, visibleRegion: region)
        #expect(result?.name == "Utah")
        #expect(result?.count == 4)
    }

    @Test func regionLabelReturnsNilOnExactTie() throws {
        // WR-05: 2 Utah + 2 Arizona is NOT a majority (2*2 > 4 is false). Before the
        // strict `>` fix, the >= guard passed and the header displayed whichever
        // region dictionary hashing happened to favor — nondeterministically.
        let container = try makeContainer()
        let context = ModelContext(container)
        let p1 = SavedPlace(name: "Zion", type: .park, latitude: 37.3, longitude: -112.9)
        p1.region = "Utah"
        let p2 = SavedPlace(name: "Bryce", type: .park, latitude: 37.6, longitude: -112.2)
        p2.region = "Utah"
        let p3 = SavedPlace(name: "Grand Canyon", type: .park, latitude: 36.1, longitude: -112.1)
        p3.region = "Arizona"
        let p4 = SavedPlace(name: "Horseshoe Bend", type: .viewpoint, latitude: 36.9, longitude: -111.5)
        p4.region = "Arizona"
        context.insert(p1)
        context.insert(p2)
        context.insert(p3)
        context.insert(p4)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 37.0, longitude: -112.0),
            span: MKCoordinateSpan(latitudeDelta: 4.0, longitudeDelta: 4.0)
        )
        let result = regionLabel(for: places, visibleRegion: region)
        #expect(result == nil)
    }

    @Test func regionLabelReturnsNilWhenRegionIndeterminate() throws {
        let container = try makeContainer()
        let context = ModelContext(container)
        // 2 Utah + 2 Colorado + 1 Nevada — no region reaches >50% plurality (2*2=4 < 5)
        let p1 = SavedPlace(name: "Zion", type: .park, latitude: 37.3, longitude: -112.9)
        p1.region = "Utah"
        let p2 = SavedPlace(name: "Bryce", type: .park, latitude: 37.6, longitude: -112.2)
        p2.region = "Utah"
        let p3 = SavedPlace(name: "Mesa Verde", type: .park, latitude: 37.2, longitude: -108.5)
        p3.region = "Colorado"
        let p4 = SavedPlace(name: "Rocky Mountain", type: .park, latitude: 40.3, longitude: -105.7)
        p4.region = "Colorado"
        let p5 = SavedPlace(name: "Valley of Fire", type: .park, latitude: 36.5, longitude: -114.5)
        p5.region = "Nevada"
        context.insert(p1)
        context.insert(p2)
        context.insert(p3)
        context.insert(p4)
        context.insert(p5)
        try context.save()
        let places = try context.fetch(FetchDescriptor<SavedPlace>())
        // Wide bounding box that covers all 5 pins
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 38.5, longitude: -111.0),
            span: MKCoordinateSpan(latitudeDelta: 8.0, longitudeDelta: 12.0)
        )
        let result = regionLabel(for: places, visibleRegion: region)
        #expect(result == nil)
    }
}
