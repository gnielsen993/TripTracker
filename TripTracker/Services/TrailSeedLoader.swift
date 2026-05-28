//
//  TrailSeedLoader.swift
//  TripTracker
//
//  Decodes the bundled trails.json seed file and seeds the SwiftData Trail store once.
//  Idempotent: seeds only when the Trail store is empty to avoid duplicating records
//  on every launch or fighting CloudKit sync.
//
//  Resilient to bad data: unexpected difficulty strings degrade to "moderate" (never crash).
//  All decode failures use try? guards per threat T-03-06 (ASVS V5 input validation).
//

import Foundation
import SwiftData

// MARK: - TrailSeedData

/// Codable struct mapping to the bundled trails.json schema.
/// Fields: name, region, difficulty ("easy"|"moderate"|"hard"|"strenuous"), description.
struct TrailSeedData: Sendable {
    let name: String
    let region: String
    let difficulty: String
    let description: String
}

extension TrailSeedData: Decodable {
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.name = try container.decode(String.self, forKey: .name)
        self.region = try container.decode(String.self, forKey: .region)
        self.difficulty = try container.decode(String.self, forKey: .difficulty)
        self.description = try container.decode(String.self, forKey: .description)
    }

    private enum CodingKeys: String, CodingKey {
        case name, region, difficulty, description
    }
}

// MARK: - TrailSeedLoader

/// Namespace for bundled trail seed operations.
enum TrailSeedLoader {

    // MARK: - Load seed data

    /// Decode the bundled trails.json file into an array of TrailSeedData values.
    ///
    /// - Returns: Array of decoded trail seed records.
    /// - Throws: If the bundled file is missing or its JSON cannot be decoded as `[TrailSeedData]`.
    nonisolated static func loadSeedData() throws -> [TrailSeedData] {
        guard let url = Bundle.main.url(forResource: "trails.json", withExtension: nil) else {
            throw TrailSeedLoaderError.bundleFileMissing("trails.json")
        }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return try JSONDecoder().decode([TrailSeedData].self, from: data)
    }

    // MARK: - Seed if needed

    /// Seed Trail records from bundled trails.json into the given ModelContext.
    ///
    /// Idempotent: no records are inserted if the Trail store already contains entries.
    /// Unexpected difficulty strings degrade to "moderate" (no force-unwrap, no crash).
    ///
    /// - Parameter context: The `ModelContext` to insert Trail records into.
    ///   Must be called on the context's owning actor (@MainActor for the primary context).
    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        // Check if store already has trails — if so, skip seeding (idempotent)
        guard (try? context.fetchCount(FetchDescriptor<Trail>())) ?? 0 == 0 else {
            return
        }

        // Decode seed data — non-fatal on failure
        guard let seedData = try? loadSeedData() else {
            return
        }

        for seed in seedData {
            let trail = Trail()
            trail.name = seed.name
            trail.region = seed.region
            trail.descriptionText = seed.description
            // Guard difficulty: unexpected value degrades to "moderate" (T-03-06 resilience)
            trail.difficultyRaw = TrailDifficulty(rawValue: seed.difficulty)?.rawValue ?? "moderate"
            context.insert(trail)
        }

        try? context.save()
    }
}

// MARK: - Errors

enum TrailSeedLoaderError: Error, LocalizedError {
    case bundleFileMissing(String)

    var errorDescription: String? {
        switch self {
        case .bundleFileMissing(let name):
            return "Bundled seed file '\(name)' not found in app bundle."
        }
    }
}
