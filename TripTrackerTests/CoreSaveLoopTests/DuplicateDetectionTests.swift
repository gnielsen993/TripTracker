// TDD RED — AddPlaceViewModel does not exist yet. Wave 1 ships TripTracker/Features/Capture/AddPlaceViewModel.swift to make these pass.
import Testing
import CoreLocation
@testable import TripTracker

struct DuplicateDetectionTests {
    private func makeViewModel() -> AddPlaceViewModel {
        AddPlaceViewModel()
    }
    @Test func detectsDuplicateWithin500m() {
        let vm = makeViewModel()
        let existingPlace = SavedPlace(name: "Nearby", type: .hike, latitude: 37.2996, longitude: -112.9480)
        let candidate = CLLocationCoordinate2D(latitude: 37.3000, longitude: -112.9480)
        let result = vm.checkForDuplicate(coordinate: candidate, in: [existingPlace], thresholdMeters: 500)
        #expect(result != nil)
    }
    @Test func noDuplicateWhenFarAway() {
        let vm = makeViewModel()
        let grandCanyon = SavedPlace(name: "Grand Canyon", type: .park, latitude: 36.1069, longitude: -112.1129)
        let zion = CLLocationCoordinate2D(latitude: 37.2996, longitude: -112.9480)
        let result = vm.checkForDuplicate(coordinate: zion, in: [grandCanyon], thresholdMeters: 500)
        #expect(result == nil)
    }
    @Test func noDuplicateWhenEmptyList() {
        let vm = makeViewModel()
        let candidate = CLLocationCoordinate2D(latitude: 37.3000, longitude: -112.9480)
        let result = vm.checkForDuplicate(coordinate: candidate, in: [], thresholdMeters: 500)
        #expect(result == nil)
    }
    @Test func detectsExactCoordinateMatch() {
        let vm = makeViewModel()
        let place = SavedPlace(name: "Exact", type: .viewpoint, latitude: 37.3000, longitude: -112.9480)
        let candidate = CLLocationCoordinate2D(latitude: 37.3000, longitude: -112.9480)
        let result = vm.checkForDuplicate(coordinate: candidate, in: [place], thresholdMeters: 500)
        #expect(result != nil)
    }
}
