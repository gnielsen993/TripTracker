//
//  NPSDataActor.swift
//  TripTracker
//
//  NPSService protocol, Codable response structs, and @ModelActor skeleton.
//  Real network fetch + SwiftData insert lands in Plan 03-05.
//  The static decodeParks(from:) helper is unit-testable without a network call.
//
//  NOTE: NPSPark.latitude and .longitude are STRING fields — the NPS API returns
//  string-encoded coordinates (e.g. "37.5858662"). Use Double(park.latitude) to convert.
//

import Foundation
import SwiftData

// MARK: - Protocol

/// Defines the contract for fetching and caching National Park Service data.
/// Conforming types must be Sendable so they can be injected across actor boundaries.
protocol NPSService: Sendable {
    /// Fetch parks from the NPS API and cache them in SwiftData.
    /// - Parameter apiKey: The NPS API key (Info.plist NPS_API_KEY; DEMO_KEY for dev).
    func fetchAndCacheParks(apiKey: String) async throws
}

// MARK: - Codable Response Structs

/// Top-level NPS API response wrapper.
struct NPSParksResponse: Codable, Sendable {
    let data: [NPSPark]
}

/// A single park entry from the NPS API.
/// latitude and longitude are Strings — NPS API returns "37.5858662" not 37.5858662.
struct NPSPark: Codable, Sendable {
    let parkCode: String
    let name: String
    let fullName: String
    let description: String
    let latitude: String    // STRING — requires Double(park.latitude) conversion
    let longitude: String   // STRING — requires Double(park.longitude) conversion
    let states: String
}

// MARK: - @ModelActor Skeleton

/// Background actor for NPS API fetch and SwiftData NationalPark cache writes.
/// Uses @ModelActor macro which auto-generates modelContainer and modelContext properties.
/// Real network + insert logic lands in Plan 03-05.
@ModelActor
actor NPSDataActor: NPSService {

    /// Fetch and cache National Park data from the NPS API.
    ///
    /// This plan (03-01) provides only the skeleton — throws immediately.
    /// Plan 03-05 replaces the body with: cache freshness gate, URLSession fetch,
    /// decode via decodeParks(from:), delete old cache, insert new NationalPark records.
    func fetchAndCacheParks(apiKey: String) async throws {
        // RED skeleton — throws until Plan 03-05 implements the full body.
        throw NSError(domain: "NPSDataActor", code: -1,
                      userInfo: [NSLocalizedDescriptionKey: "Not implemented — see Plan 03-05"])
    }

    // MARK: - Static Parser Helper

    /// Decodes a raw NPS API JSON response into an array of NPSPark values.
    ///
    /// Extracted as a static helper so NPSParserTests can call it without
    /// a network round-trip or a full @ModelActor context.
    ///
    /// - Parameter data: Raw JSON data from the NPS parks endpoint.
    /// - Returns: Array of decoded NPSPark values.
    /// - Throws: If the data cannot be decoded as NPSParksResponse.
    static func decodeParks(from data: Data) throws -> [NPSPark] {
        return try JSONDecoder().decode(NPSParksResponse.self, from: data).data
    }
}
