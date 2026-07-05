//
//  MockReverseGeocoder.swift
//  TripTrackerTests
//
//  Mock conformer for the ReverseGeocoding protocol.
//  Returns canned (stateCode, countryCode) tuples for given coordinates.
//  Never calls a live geocoder — behavior is deterministic and host-safe (MEMORY: mock geocoding in tests).
//
//  WR-13: class-based (was a struct) so `callCount` actually increments — the struct
//  version declared a callCount that could never be mutated from the nonmutating
//  protocol method, making "geocoder was not called" assertions impossible.
//  @unchecked Sendable is safe: callCount is NSLock-guarded and the canned responses
//  are configured before the mock is handed to a resolver.
//
//  Target membership: TripTrackerTests ONLY — never in TripTracker production target.
//

import Foundation
@testable import TripTracker

/// Canned geocode response keyed by a coordinate pair rounded to 4 decimal places.
final class MockReverseGeocoder: ReverseGeocoding, @unchecked Sendable {
    struct Response: Sendable {
        let stateCode: String?
        let countryCode: String?
    }

    private let lock = NSLock()
    private var _callCount = 0

    /// Number of reverseGeocode invocations — assert `== 0` in tests that promise
    /// the geocoder fallback was skipped (WR-13).
    var callCount: Int {
        lock.withLock { _callCount }
    }

    /// Keyed responses: key is "\(lat.4f),\(lon.4f)". Configure before use.
    var responses: [String: Response] = [:]

    /// Default response returned when no key matches.
    var defaultResponse: Response = Response(stateCode: nil, countryCode: nil)

    func reverseGeocode(latitude: Double, longitude: Double) async -> (stateCode: String?, countryCode: String?) {
        lock.withLock { _callCount += 1 }
        let key = String(format: "%.4f,%.4f", latitude, longitude)
        let response = responses[key] ?? defaultResponse
        return (stateCode: response.stateCode, countryCode: response.countryCode)
    }

    /// Helper — build a mock seeded with a single known coordinate response.
    static func stubbedUS(lat: Double, lon: Double, stateCode: String, countryCode: String = "US") -> MockReverseGeocoder {
        let mock = MockReverseGeocoder()
        let key = String(format: "%.4f,%.4f", lat, lon)
        mock.responses[key] = Response(stateCode: stateCode, countryCode: countryCode)
        return mock
    }

    static func stubbedInternational(lat: Double, lon: Double, countryCode: String) -> MockReverseGeocoder {
        let mock = MockReverseGeocoder()
        let key = String(format: "%.4f,%.4f", lat, lon)
        mock.responses[key] = Response(stateCode: nil, countryCode: countryCode)
        return mock
    }
}
