//
//  NPSDataActor.swift
//  TripTracker
//
//  NPSService protocol, Codable response structs, and @ModelActor implementation.
//  Real network fetch with URLSession, 30-day cache gate, and background SwiftData insert.
//
//  NOTE: NPSPark.latitude and .longitude are STRING fields — the NPS API returns
//  string-encoded coordinates (e.g. "37.5858662"). Use Double(park.latitude) to convert.
//  Parks with un-parseable coordinates are skipped (guard, not crash) per Pitfall 3.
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
//
// These structs are pure value types that cross actor boundaries.
// `nonisolated` conformances are required because the project uses
// `-default-isolation=MainActor` which would otherwise infer @MainActor
// isolation on Codable conformances (breaking the nonisolated decode path).

/// Top-level NPS API response wrapper.
struct NPSParksResponse: Sendable {
    let data: [NPSPark]
}

extension NPSParksResponse: Decodable {
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.data = try container.decode([NPSPark].self, forKey: .data)
    }

    private enum CodingKeys: String, CodingKey {
        case data
    }
}

/// A single park entry from the NPS API.
/// latitude and longitude are Strings — NPS API returns "37.5858662" not 37.5858662.
struct NPSPark: Sendable {
    let parkCode: String
    let name: String
    let fullName: String
    let description: String
    let latitude: String    // STRING — requires Double(park.latitude) conversion
    let longitude: String   // STRING — requires Double(park.longitude) conversion
    let states: String
}

extension NPSPark: Decodable {
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.parkCode = try container.decode(String.self, forKey: .parkCode)
        self.name = try container.decode(String.self, forKey: .name)
        self.fullName = try container.decode(String.self, forKey: .fullName)
        self.description = try container.decode(String.self, forKey: .description)
        self.latitude = try container.decode(String.self, forKey: .latitude)
        self.longitude = try container.decode(String.self, forKey: .longitude)
        self.states = try container.decode(String.self, forKey: .states)
    }

    private enum CodingKeys: String, CodingKey {
        case parkCode, name, fullName, description, latitude, longitude, states
    }
}

// MARK: - @ModelActor Implementation

/// Background actor for NPS API fetch and SwiftData NationalPark cache writes.
/// Uses @ModelActor macro which auto-generates modelContainer and modelContext properties.
/// All SwiftData writes are isolated to this actor — never create a background
/// ModelContext manually.
@ModelActor
actor NPSDataActor: NPSService {

    // MARK: - 30-day cache constant

    /// 30 days in seconds. Cache is considered fresh if the newest NationalPark.cachedAt
    /// is within this interval of the current date.
    private nonisolated static let cacheTTL: TimeInterval = 30 * 24 * 3600

    // MARK: - Network fetch + cache

    /// Fetch and cache National Park data from the NPS API.
    ///
    /// - Checks for a fresh cache (< 30 days old) and returns early if found.
    /// - Fetches from `https://developer.nps.gov/api/v1/parks?limit=500&api_key=\(apiKey)`.
    /// - Parses the response via `decodeParks(from:)`.
    /// - Deletes stale cache and inserts fresh `NationalPark` records.
    /// - Skips parks with un-parseable string coordinates (Pitfall 3).
    func fetchAndCacheParks(apiKey: String) async throws {
        // Cache freshness gate: fetch the most recently cached park
        let descriptor = FetchDescriptor<NationalPark>(
            sortBy: [SortDescriptor(\.cachedAt, order: .reverse)]
        )
        if let newest = try? modelContext.fetch(descriptor).first,
           Date().timeIntervalSince(newest.cachedAt) < Self.cacheTTL {
            // Cache is fresh — skip network call
            return
        }

        // Build URL via URLComponents so the apiKey is percent-encoded and cannot
        // inject additional query parameters (CR-03 — URL injection guard).
        var components = URLComponents(string: "https://developer.nps.gov/api/v1/parks")!
        components.queryItems = [
            URLQueryItem(name: "limit", value: "500"),
            URLQueryItem(name: "api_key", value: apiKey)
        ]
        guard let url = components.url else {
            throw NPSDataActorError.invalidURL
        }

        // Fetch from NPS API (ATS enforces HTTPS; no cleartext allowed)
        let (data, _) = try await URLSession.shared.data(from: url)

        // Decode via testable static helper
        let parks = try Self.decodeParks(from: data)

        // Insert parks into SwiftData via shared insert path
        try insertParks(parks)
    }

    // MARK: - Testable insert path

    /// Delete stale cache, guard-convert string coordinates, and insert fresh NationalPark records.
    ///
    /// Extracted so tests can call this directly without a network round-trip.
    /// `fetchAndCacheParks` delegates to this method after decoding the network response.
    ///
    /// - Parameter parks: Array of decoded `NPSPark` values (Sendable value types).
    ///
    /// Transactional safety (CR-02): the cache is only wiped when `parks` is non-empty,
    /// so a failed decode or empty response never leaves the store with zero records.
    /// The delete error is propagated (not silenced with try?) so store errors surface.
    func insertParks(_ parks: [NPSPark]) throws {
        // Guard: never wipe the cache if there is nothing to replace it with (CR-02).
        guard !parks.isEmpty else { return }

        // Delete stale cache — propagate any store error (do NOT use try?)
        try modelContext.delete(model: NationalPark.self)

        // Insert fresh records — skip parks with un-parseable coordinates (Pitfall 3)
        for park in parks {
            guard let lat = Double(park.latitude),
                  let lon = Double(park.longitude) else {
                continue  // Pitfall 3: skip bad coordinates, never crash
            }
            let model = NationalPark()
            model.parkCode = park.parkCode
            model.name = park.name
            model.fullName = park.fullName
            model.descriptionText = park.description
            model.latitude = lat
            model.longitude = lon
            model.states = park.states
            model.cachedAt = .now
            modelContext.insert(model)
        }

        try modelContext.save()
    }

    // MARK: - Static Parser Helper

    /// Decodes a raw NPS API JSON response into an array of NPSPark values.
    ///
    /// Extracted as a static helper so NPSParserTests can call it without
    /// a network round-trip or a full @ModelActor context.
    ///
    /// `nonisolated` so tests can call it synchronously without actor hop.
    ///
    /// - Parameter data: Raw JSON data from the NPS parks endpoint.
    /// - Returns: Array of decoded NPSPark values.
    /// - Throws: If the data cannot be decoded as NPSParksResponse.
    nonisolated static func decodeParks(from data: Data) throws -> [NPSPark] {
        return try JSONDecoder().decode(NPSParksResponse.self, from: data).data
    }
}

// MARK: - Errors

enum NPSDataActorError: Error, LocalizedError {
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Failed to construct a valid NPS API URL."
        }
    }
}
