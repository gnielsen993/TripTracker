//
//  RegionResolverTests.swift
//  TripTrackerTests
//
//  TDD tests for RegionResolver (Task 1) and RegionCatalog + canonical stats (Task 2).
//  All geocoder tests inject MockReverseGeocoder — no live MKReverseGeocodingRequest calls.
//  (MEMORY: mock geocoding in tests — on-device/simulator behavior differs from host.)
//
//  Plan 08-02: RegionResolver + additive canonical fields + Passport re-key.
//

import Foundation
import Testing
import SwiftData
@testable import TripTracker

// MARK: - RegionResolverTests

@MainActor
struct RegionResolverTests {

    // MARK: - Test: 2-letter code passes through without calling geocoder

    @Test func resolveWith2LetterAdminAreaSkipsGeocoder() async {
        // Given a hint whose administrativeArea is already "UT", the resolver must
        // return the code directly without a reverse-geocode round trip (WR-13:
        // this test previously never asserted the call count it promised).
        let countingMock = MockReverseGeocoder()
        let resolver = RegionResolver(geocoder: countingMock)

        let result = await resolver.resolve(
            latitude: 37.2982,
            longitude: -113.0263,
            administrativeArea: "UT",
            isoCountryCode: "US"
        )

        #expect(result.stateCode == "UT")
        #expect(result.countryCode == "US")
        #expect(countingMock.callCount == 0, "2-letter USPS hint must skip the geocoder")
    }

    // MARK: - Test: nil administrativeArea → reverse-geocode fallback fires

    @Test func resolveWithNilAdminAreaCallsGeocoder() async {
        // Zion coordinate — mock returns "UT"/"US"
        let zionLat = 37.2982
        let zionLon = -113.0263
        let mock = MockReverseGeocoder.stubbedUS(lat: zionLat, lon: zionLon, stateCode: "UT")
        let resolver = RegionResolver(geocoder: mock)

        let result = await resolver.resolve(
            latitude: zionLat,
            longitude: zionLon,
            administrativeArea: nil,
            isoCountryCode: nil
        )

        #expect(result.stateCode == "UT")
        #expect(result.countryCode == "US")
    }

    // MARK: - Test: full state name maps to USPS code

    @Test func resolveWithFullStateNameMapsToCode() async {
        // "Utah" → "UT" without invoking geocoder
        let mock = MockReverseGeocoder()  // default returns nil — should not be called
        let resolver = RegionResolver(geocoder: mock)

        let result = await resolver.resolve(
            latitude: 37.2982,
            longitude: -113.0263,
            administrativeArea: "Utah",
            isoCountryCode: "US"
        )

        #expect(result.stateCode == "UT")
        #expect(result.countryCode == "US")
        #expect(mock.callCount == 0, "Full US state name hint must skip the geocoder")
    }

    // MARK: - Test: coordinate outside US → countryCode returned, stateCode nil

    @Test func resolveOutsideUSReturnsCountryCodeOnly() async {
        // Paris coordinate
        let parisLat = 48.8566
        let parisLon = 2.3522
        let mock = MockReverseGeocoder.stubbedInternational(lat: parisLat, lon: parisLon, countryCode: "FR")
        let resolver = RegionResolver(geocoder: mock)

        let result = await resolver.resolve(
            latitude: parisLat,
            longitude: parisLon,
            administrativeArea: nil,
            isoCountryCode: nil
        )

        #expect(result.stateCode == nil)
        #expect(result.countryCode == "FR")
    }

    // MARK: - Test: geocoder returning a value means BOTH codes are not nil simultaneously

    @Test func geocoderValuePreventsDoubleNil() async {
        let lat = 51.5074
        let lon = -0.1278
        let mock = MockReverseGeocoder.stubbedInternational(lat: lat, lon: lon, countryCode: "GB")
        let resolver = RegionResolver(geocoder: mock)

        let result = await resolver.resolve(
            latitude: lat,
            longitude: lon,
            administrativeArea: nil,
            isoCountryCode: nil
        )

        // When the geocoder resolves something, at least one code must be non-nil
        let hasAtLeastOneCode = result.stateCode != nil || result.countryCode != nil
        #expect(hasAtLeastOneCode)
    }

    // MARK: - Test: foreign admin areas colliding with USPS codes are NOT US states (WR-01)

    @Test func foreignAdminAreaCollidingWithUSPSCodeIsNotAState() async {
        // Perth: administrativeArea "WA" (Western Australia), isoCountryCode "AU".
        // Without the country gate this persisted stateCode "WA" (Washington)
        // and countryCode "AU" — filling Washington teal for an Australian save.
        let mock = MockReverseGeocoder()  // must not be consulted for the state
        let resolver = RegionResolver(geocoder: mock)

        let result = await resolver.resolve(
            latitude: -31.9523,
            longitude: 115.8613,
            administrativeArea: "WA",
            isoCountryCode: "AU"
        )

        #expect(result.stateCode == nil)
        #expect(result.countryCode == "AU")
    }

    @Test func foreignFullNameCollidingWithStateNameIsNotAState() async {
        // Tbilisi: administrativeArea could read "Georgia" with isoCountryCode "GE".
        let mock = MockReverseGeocoder.stubbedInternational(lat: 41.7151, lon: 44.8271, countryCode: "GE")
        let resolver = RegionResolver(geocoder: mock)

        let result = await resolver.resolve(
            latitude: 41.7151,
            longitude: 44.8271,
            administrativeArea: "Georgia",
            isoCountryCode: "GE"
        )

        #expect(result.stateCode == nil)
        #expect(result.countryCode == "GE")
    }

    // MARK: - Test: free-text descriptive region does NOT become stateCode

    @Test func freeTextRegionDoesNotBecomesStateCode() async {
        // "Southern Utah" is a descriptive region, not a USPS state code or full name
        let mock = MockReverseGeocoder()  // no-op
        let resolver = RegionResolver(geocoder: mock)

        let result = await resolver.resolve(
            latitude: 37.2982,
            longitude: -113.0263,
            administrativeArea: "Southern Utah",
            isoCountryCode: "US"
        )

        // "Southern Utah" is not a known state code or name → should fall back to geocoder
        // Geocoder mock returns nil for this coordinate, so stateCode stays nil
        #expect(result.stateCode == nil)
    }
}

// MARK: - RegionCatalogTests (Task 2)

/// Tests for the RegionCatalog code↔GeoJSON-name lookup table.
/// No geocoder, no SwiftData — pure in-memory assertions.
struct RegionCatalogTests {

    // MARK: - State code → GeoJSON feature name

    @Test func utMapsToUtah() {
        #expect(RegionCatalog.geoJSONStateName(forCode: "UT") == "Utah")
    }

    @Test func caMapsToCalifonia() {
        #expect(RegionCatalog.geoJSONStateName(forCode: "CA") == "California")
    }

    @Test func unknownStateCodeReturnsNil() {
        #expect(RegionCatalog.geoJSONStateName(forCode: "XX") == nil)
    }

    @Test func stateCodeLookupIsCaseInsensitive() {
        // Lowercase input must still resolve (uppercased internally)
        #expect(RegionCatalog.geoJSONStateName(forCode: "ut") == "Utah")
    }

    // MARK: - Country code → GeoJSON feature name

    @Test func usMapsToUnitedStatesOfAmerica() {
        #expect(RegionCatalog.geoJSONCountryName(forCode: "US") == "United States of America")
    }

    @Test func frMapsToFrance() {
        #expect(RegionCatalog.geoJSONCountryName(forCode: "FR") == "France")
    }

    @Test func unknownCountryCodeReturnsNil() {
        #expect(RegionCatalog.geoJSONCountryName(forCode: "ZZ") == nil)
    }

    // MARK: - Full name → state code (reverse lookup)

    @Test func utahMapsToUT() {
        #expect(RegionCatalog.stateCode(forName: "Utah") == "UT")
    }

    @Test func stateNameLookupIsCaseInsensitive() {
        #expect(RegionCatalog.stateCode(forName: "utah") == "UT")
        #expect(RegionCatalog.stateCode(forName: "UTAH") == "UT")
    }

    @Test func freeTextRegionDoesNotResolveToStateCode() {
        // "Southern Utah" is a descriptive region — not in the name table
        #expect(RegionCatalog.stateCode(forName: "Southern Utah") == nil)
    }
}

// MARK: - CanonicalStatsTests (Task 2)

/// Verifies that computeStats deduplicates by canonical stateCode/countryCode,
/// not by free-text region — fixing the vocabulary mismatch root cause 3.
/// Uses an in-memory SwiftData container (Schema(SchemaV4.models)) per MEMORY:
/// cross-version cast crash — test container must match the fetched type's schema.
@MainActor
struct CanonicalStatsTests {

    private func makeContainer() throws -> ModelContainer {
        let schema = Schema(SchemaV4.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }

    // Task 2 behavior: two "Southern Utah" places with stateCode "UT" → statesVisited == 1
    @Test func twoPlacesWithSameStateCodeCountAsOne() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Both have descriptive region "Southern Utah" but canonical stateCode "UT"
        let place1 = SavedPlace(name: "Zion NP", region: "Southern Utah", stateCode: "UT", countryCode: "US", status: .visited)
        let place2 = SavedPlace(name: "Bryce Canyon", region: "Southern Utah", stateCode: "UT", countryCode: "US", status: .visited)
        context.insert(place1)
        context.insert(place2)
        try context.save()

        let stats = computeStats(context: context)
        #expect(stats.placesVisited == 2)
        #expect(stats.statesVisited == 1)    // "UT" appears twice but Set dedup → 1
        #expect(stats.countriesVisited == 1) // "US"
    }

    // Task 2 behavior: place with free-text region but NO stateCode does not inflate count
    @Test func placeWithNoStateCodeDoesNotInflateStateCount() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        // Has a descriptive region but nil stateCode — should NOT count as a state
        let place = SavedPlace(name: "Southern Utah Adventure", region: "Southern Utah", status: .visited)
        context.insert(place)
        try context.save()

        let stats = computeStats(context: context)
        #expect(stats.placesVisited == 1)
        #expect(stats.statesVisited == 0)    // nil stateCode → no state counted
        #expect(stats.countriesVisited == 0) // nil countryCode → no country counted
    }

    // Task 2 behavior: places with different canonical codes are distinct
    @Test func placesWithDifferentStateCodesCountAsTwoStates() throws {
        let container = try makeContainer()
        let context = ModelContext(container)

        let place1 = SavedPlace(name: "Zion NP", stateCode: "UT", countryCode: "US", status: .visited)
        let place2 = SavedPlace(name: "Rocky Mountain NP", stateCode: "CO", countryCode: "US", status: .visited)
        context.insert(place1)
        context.insert(place2)
        try context.save()

        let stats = computeStats(context: context)
        #expect(stats.statesVisited == 2)
        #expect(stats.countriesVisited == 1)
    }
}
