//
//  MultiDaySelectionTests.swift
//  TripTrackerTests
//
//  TDD RED → GREEN for:
//    1. shouldSearch(query:resolvedName:) — guards the onChange re-search loop
//    2. poiCategory(forRaw:) → PlaceType mapping
//    3. filterMustIncludePlaces(places:query:) — case-insensitive name filter
//
//  All functions are pure (no MKLocalSearch, no live services) — safe on all platforms.
//  Swift-Testing struct name drives -only-testing: TripTrackerTests/MultiDaySelectionTests
//

import Foundation
import Testing
import MapKit
@testable import TripTracker

@MainActor
struct MultiDaySelectionTests {

    // MARK: - shouldSearch guard

    @Test func shouldSearch_whenQueryEqualsResolvedName_returnsFalse() {
        // After selectLocation writes back locationQuery = resolvedLocationName,
        // the onChange should NOT re-trigger search.
        let result = shouldSearch(query: "Zion National Park", resolvedName: "Zion National Park")
        #expect(result == false)
    }

    @Test func shouldSearch_whenQueryDiffersFromResolvedName_returnsTrue() {
        // User is actively typing — search should fire.
        let result = shouldSearch(query: "Zion", resolvedName: "Zion National Park")
        #expect(result == true)
    }

    @Test func shouldSearch_whenResolvedNameIsEmpty_returnsTrue() {
        // Nothing has been resolved yet — treat any query as active typing.
        let result = shouldSearch(query: "Southern Utah", resolvedName: "")
        #expect(result == true)
    }

    @Test func shouldSearch_whenBothEmpty_returnsFalse() {
        // Empty query with no resolved name — no search needed.
        let result = shouldSearch(query: "", resolvedName: "")
        #expect(result == false)
    }

    // MARK: - POI category → PlaceType mapping

    @Test func poiMapping_nationalPark_returnspark() {
        let result = placeType(forPOICategoryRaw: "MKPOICategoryNationalPark")
        #expect(result == .park)
    }

    @Test func poiMapping_park_returnspark() {
        let result = placeType(forPOICategoryRaw: "MKPOICategoryPark")
        #expect(result == .park)
    }

    @Test func poiMapping_restaurant_returnsRestaurant() {
        let result = placeType(forPOICategoryRaw: "MKPOICategoryRestaurant")
        #expect(result == .restaurant)
    }

    @Test func poiMapping_foodMarket_returnsRestaurant() {
        let result = placeType(forPOICategoryRaw: "MKPOICategoryFoodMarket")
        #expect(result == .restaurant)
    }

    @Test func poiMapping_hotel_returnsLodging() {
        let result = placeType(forPOICategoryRaw: "MKPOICategoryHotel")
        #expect(result == .lodging)
    }

    @Test func poiMapping_landmark_returnsViewpoint() {
        // WR-15: .viewpoint was previously unreachable — every arm matched
        // phantom raw strings that exist in no SDK. .landmark is the real
        // SDK category and must map to .viewpoint.
        let result = placeType(forPOICategoryRaw: MKPointOfInterestCategory.landmark.rawValue)
        #expect(result == .viewpoint)
    }

    @Test func poiMapping_campground_returnsLodging() {
        let result = placeType(forPOICategoryRaw: MKPointOfInterestCategory.campground.rawValue)
        #expect(result == .lodging)
    }

    @Test func poiMapping_beach_returnsPark() {
        let result = placeType(forPOICategoryRaw: MKPointOfInterestCategory.beach.rawValue)
        #expect(result == .park)
    }

    @Test func poiMapping_unknown_returnsOther() {
        let result = placeType(forPOICategoryRaw: "MKPOICategoryUnknownGibberish")
        #expect(result == .other)
    }

    @Test func poiMapping_nil_returnsOther() {
        let result = placeType(forPOICategoryRaw: nil)
        #expect(result == .other)
    }

    // MARK: - Must-include filter

    @Test func mustIncludeFilter_emptyQuery_returnsAll() {
        let names = ["Zion", "Bryce Canyon", "Arches"]
        let result = filterMustInclude(names: names, query: "")
        #expect(result == names)
    }

    @Test func mustIncludeFilter_caseInsensitiveMatch() {
        let names = ["Zion National Park", "Bryce Canyon", "Arches"]
        let result = filterMustInclude(names: names, query: "zion")
        #expect(result == ["Zion National Park"])
    }

    @Test func mustIncludeFilter_partialMatch() {
        let names = ["Zion National Park", "Bryce Canyon", "Arches National Park"]
        let result = filterMustInclude(names: names, query: "national")
        #expect(result == ["Zion National Park", "Arches National Park"])
    }

    @Test func mustIncludeFilter_noMatch_returnsEmpty() {
        let names = ["Zion", "Bryce Canyon", "Arches"]
        let result = filterMustInclude(names: names, query: "Yellowstone")
        #expect(result.isEmpty)
    }
}
