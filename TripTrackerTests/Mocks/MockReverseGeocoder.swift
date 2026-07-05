//
//  MockReverseGeocoder.swift
//  TripTrackerTests
//
//  Mock conformer for the ReverseGeocoding protocol.
//  Returns canned (stateCode, countryCode) tuples for given coordinates.
//  Never calls a live geocoder — behavior is deterministic and host-safe (MEMORY: mock geocoding in tests).
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
@testable import TripTracker

/// Canned geocode response keyed by a coordinate pair rounded to 4 decimal places.
struct MockReverseGeocoder: ReverseGeocoding {
    struct Response: Sendable {
        let stateCode: String?
        let countryCode: String?
    }

    /// Call count — verifiable in tests that assert the fallback fires (or doesn't).
    private(set) var callCount: Int = 0

    /// Keyed responses: key is "\(lat.4f),\(lon.4f)"
    var responses: [String: Response] = [:]

    /// Default response returned when no key matches.
    var defaultResponse: Response = Response(stateCode: nil, countryCode: nil)

    func reverseGeocode(latitude: Double, longitude: Double) async -> (stateCode: String?, countryCode: String?) {
        let key = String(format: "%.4f,%.4f", latitude, longitude)
        let response = responses[key] ?? defaultResponse
        return (stateCode: response.stateCode, countryCode: response.countryCode)
    }

    /// Helper — build a mock seeded with a single known coordinate response.
    static func stubbedUS(lat: Double, lon: Double, stateCode: String, countryCode: String = "US") -> MockReverseGeocoder {
        var mock = MockReverseGeocoder()
        let key = String(format: "%.4f,%.4f", lat, lon)
        mock.responses[key] = Response(stateCode: stateCode, countryCode: countryCode)
        return mock
    }

    static func stubbedInternational(lat: Double, lon: Double, countryCode: String) -> MockReverseGeocoder {
        var mock = MockReverseGeocoder()
        let key = String(format: "%.4f,%.4f", lat, lon)
        mock.responses[key] = Response(stateCode: nil, countryCode: countryCode)
        return mock
    }
}
