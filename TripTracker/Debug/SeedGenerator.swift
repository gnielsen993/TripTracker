//
//  SeedGenerator.swift
//  TripTracker
//
//  DEBUG-ONLY synthetic data generator for map performance profiling (D-12).
//
//  The entire type is wrapped in `#if DEBUG` so it is COMPILED OUT of Release
//  builds — it must not exist in the shipping binary (T-06-10). Its only entry
//  point is the matching `#if DEBUG Section("Developer")` in SettingsView.
//
//  Pattern: mirrors ImportBatchActor.swift — @ModelActor + one explicit
//  `try modelContext.save()` after the insert loop (background contexts do not
//  autosave, Phase 4 Pitfall 7).
//

#if DEBUG

import Foundation
import SwiftData

/// Background ModelActor that bulk-inserts synthetic `SavedPlace` records so the
/// saved-place map can be profiled at scale (500+ pins → 60fps gate, D-12).
///
/// Construct at the call site via `SeedGenerator(modelContainer: modelContext.container)`.
@ModelActor
actor SeedGenerator {

    /// One synthetic region: a name plus an anchor coordinate that inserted
    /// places are jittered around so pins spread realistically across the map.
    private struct SeedRegion {
        let name: String
        let latitude: Double
        let longitude: Double
    }

    private static let regions: [SeedRegion] = [
        SeedRegion(name: "Southern Utah", latitude: 37.30, longitude: -112.70),
        SeedRegion(name: "Pacific Northwest", latitude: 47.50, longitude: -121.50),
        SeedRegion(name: "Colorado Rockies", latitude: 39.60, longitude: -106.00),
        SeedRegion(name: "Southwest Texas", latitude: 29.30, longitude: -103.30),
        SeedRegion(name: "Montana", latitude: 46.90, longitude: -110.50)
    ]

    /// Insert 500 synthetic places spread across 5 regions, then save once.
    func seed500Places() throws {
        let types = PlaceType.allCases

        for i in 0..<500 {
            let region = Self.regions[i % Self.regions.count]
            // ±~0.45° jitter so pins fan out around each region anchor.
            let latJitter = Double.random(in: -0.45...0.45)
            let lonJitter = Double.random(in: -0.45...0.45)
            let type = types[i % types.count]

            let place = SavedPlace(
                name: "Test Place \(i + 1)",
                type: type,
                latitude: region.latitude + latJitter,
                longitude: region.longitude + lonJitter,
                locality: region.name,
                region: region.name,
                notes: "DEBUG seed #\(i + 1)"
            )
            modelContext.insert(place)
        }

        // REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
        try modelContext.save()
    }
}

#endif
