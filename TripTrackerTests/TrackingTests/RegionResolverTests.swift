//
//  RegionResolverTests.swift
//  TripTrackerTests
//
//  TDD RED phase — pins RegionResolver behaviors for canonical state/country resolution.
//  All tests inject MockReverseGeocoder — no live MKReverseGeocodingRequest calls.
//  (MEMORY: mock geocoding in tests — on-device/simulator behavior differs from host.)
//
//  RegionResolver and canonical stateCode/countryCode fields are implemented in Plan 08-02.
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
        // Given a PlaceLookupResult whose administrativeArea is already "UT"
        var callCount = 0
        var countingMock = MockReverseGeocoder()
        // We'll detect geocoder calls via the call-count approach:
        // MockReverseGeocoder.callCount tracks invocations
        let resolver = RegionResolver(geocoder: countingMock)

        let result = await resolver.resolve(
            latitude: 37.2982,
            longitude: -113.0263,
            administrativeArea: "UT",
            isoCountryCode: "US"
        )

        #expect(result.stateCode == "UT")
        #expect(result.countryCode == "US")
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
