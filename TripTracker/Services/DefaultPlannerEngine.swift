//
//  DefaultPlannerEngine.swift
//  TripTracker
//
//  Production implementation of PlannerEngine.
//  Day-trip generation (PLAN-01, D-01, D-02): nearest-neighbor ordering, 4–5 stop cap,
//  nil-coordinate exclusion (Pitfall 7). Radius filtering is the ViewModel's responsibility —
//  the engine receives ViewModel-pre-filtered IDs and handles nil-exclusion, ordering, and capping.
//
//  Multi-day generation (PLAN-02) implemented in Plan 05-03 via ClusterEngine.clusterPlaces.
//  MultiDayClusteringTests are GREEN as of Plan 05-03.
//
//  D-16: Deterministic, on-device planner — no live AI calls this phase.
//

import Foundation
import SwiftData
import CoreLocation

// MARK: - DefaultPlannerEngine

/// Production implementation of PlannerEngine.
///
/// Initialized with a `ModelContext` so the engine resolves `PersistentIdentifier`
/// values to coordinate snapshots using the SAME context that holds the objects.
/// This avoids cross-context identity issues with SwiftData in-memory stores.
///
/// The ViewModel creates `DefaultPlannerEngine(modelContext: modelContext)` and the
/// context is the @MainActor-bound context from the SwiftUI environment.
///
/// `generateDayTrip` receives ViewModel-pre-filtered IDs, excludes nil-coordinate places,
/// orders stops via greedy nearest-neighbor, and caps at 5 (D-02).
///
/// `generateMultiDayTrip` delegates to `ClusterEngine.clusterPlaces` (Plan 05-03).
@MainActor
final class DefaultPlannerEngine: PlannerEngine {
    private let modelContext: ModelContext

    init(modelContainer: ModelContainer) {
        // Create the context on @MainActor at init time.
        // Using the container to create a fresh context that shares the persistent store.
        self.modelContext = ModelContext(modelContainer)
    }

    /// Convenience initializer for callers that already hold a ModelContext (e.g., ViewModels).
    /// The provided context is used directly — no secondary context is created.
    init(existingContext: ModelContext) {
        self.modelContext = existingContext
    }

    /// Generates an ordered day-trip itinerary from the provided saved place IDs.
    ///
    /// Algorithm (D-01, D-02):
    /// 1. Resolve each PersistentIdentifier to a SavedPlace via `modelContext.model(for:)`.
    ///    Places with nil coordinates are excluded (Pitfall 7).
    /// 2. Order valid places via greedy nearest-neighbor from the origin (D-01).
    /// 3. Cap the result at 5 stops (D-02).
    ///
    /// - Parameters:
    ///   - places: ViewModel-pre-filtered PersistentIdentifiers (already in-radius).
    ///   - origin: The trip start coordinate.
    /// - Returns: Ordered PersistentIdentifiers for the day-trip route (max 5).
    /// - Throws: `PlannerError.insufficientPlaces` if no valid-coordinate places found.
    func generateDayTrip(
        from places: [PersistentIdentifier],
        startingAt origin: CLLocationCoordinate2D
    ) async throws -> [PersistentIdentifier] {
        guard !places.isEmpty else {
            throw PlannerError.insufficientPlaces
        }

        // Build (id, coordinate) pairs — silently exclude nil-coordinate places (Pitfall 7).
        // Use fetch on the engine's context to resolve identifiers. fetch() is more reliable
        // than model(for:) for in-memory stores, especially in parallel Swift Testing
        // environments where SwiftData's persistent identifier registry can be stale.
        let requestedIDSet = Set(places)
        let allPlaces = (try? modelContext.fetch(FetchDescriptor<SavedPlace>())) ?? []
        var idCoordPairs: [(id: PersistentIdentifier, coordinate: CLLocationCoordinate2D)] = []
        for place in allPlaces {
            let placeID = place.persistentModelID
            guard requestedIDSet.contains(placeID),
                  let coordinate = place.coordinate else {
                continue
            }
            idCoordPairs.append((id: placeID, coordinate: coordinate))
        }

        guard !idCoordPairs.isEmpty else {
            throw PlannerError.insufficientPlaces
        }

        // Order stops via greedy nearest-neighbor (D-01).
        var ordered = orderStops(idCoordPairs, from: origin)

        // Cap at 5 stops — default day-trip maximum (D-02).
        if ordered.count > 5 {
            ordered = Array(ordered.prefix(5))
        }

        return ordered
    }

    /// Generates a multi-day itinerary by clustering saved places geographically.
    ///
    /// Algorithm (D-10, D-11, D-12):
    /// 1. Resolve all PersistentIdentifiers to SavedPlace values via fetch (same approach as generateDayTrip).
    /// 2. Separate must-include places from the general candidate set.
    /// 3. Delegate to `clusterPlaces(_:intoDayCount:mustInclude:)` in ClusterEngine (seeded k-means-lite).
    /// 4. Map each ordered cluster back to `[PersistentIdentifier]` and return `[[PersistentIdentifier]]`.
    ///
    /// - Parameters:
    ///   - places: ViewModel-provided PersistentIdentifiers for all candidate places.
    ///   - numDays: Number of day clusters (k). Must be >= 1.
    ///   - mustInclude: Identifiers of places anchored to their nearest cluster (D-11).
    /// - Returns: Array of `numDays` arrays; each inner array is ordered IDs for that day.
    /// - Throws: `PlannerError.insufficientPlaces` if no valid-coordinate candidates exist.
    func generateMultiDayTrip(
        from places: [PersistentIdentifier],
        numDays: Int,
        mustInclude: [PersistentIdentifier]
    ) async throws -> [[PersistentIdentifier]] {
        guard numDays > 0, !places.isEmpty else {
            throw PlannerError.insufficientPlaces
        }

        // Resolve all candidate identifiers via fetch (same reliability as generateDayTrip).
        let requestedIDSet = Set(places)
        let mustIncludeIDSet = Set(mustInclude)
        let allPlaces = (try? modelContext.fetch(FetchDescriptor<SavedPlace>())) ?? []

        var candidatePlaces: [SavedPlace] = []
        var mustIncludePlaces: [SavedPlace] = []

        for place in allPlaces {
            let placeID = place.persistentModelID
            guard requestedIDSet.contains(placeID), place.coordinate != nil else { continue }
            candidatePlaces.append(place)
            if mustIncludeIDSet.contains(placeID) {
                mustIncludePlaces.append(place)
            }
        }

        guard !candidatePlaces.isEmpty else {
            throw PlannerError.insufficientPlaces
        }

        // Cluster via ClusterEngine (pure function — on-device, deterministic, D-16).
        let dayGroups = clusterPlaces(candidatePlaces, intoDayCount: numDays, mustInclude: mustIncludePlaces)

        // Map each ordered group of SavedPlace back to [PersistentIdentifier].
        // Build a lookup so we can find the PersistentIdentifier for each SavedPlace.id (UUID).
        var idLookup: [UUID: PersistentIdentifier] = [:]
        for place in allPlaces {
            idLookup[place.id] = place.persistentModelID
        }

        return dayGroups.map { group in
            group.compactMap { idLookup[$0.id] }
        }
    }
}

// MARK: - Errors

enum PlannerError: Error, LocalizedError {
    case notImplemented
    case insufficientPlaces

    var errorDescription: String? {
        switch self {
        case .notImplemented:
            return "This planner feature is not yet implemented (ships in a later plan)."
        case .insufficientPlaces:
            return "Not enough valid places to generate a trip."
        }
    }
}

// MARK: - Internal Helpers (file-level — accessible via @testable import TripTracker)

/// Greedy nearest-neighbor stop ordering from a starting coordinate.
///
/// Pure function — no I/O. Takes `(id, coordinate)` snapshot pairs and returns
/// PersistentIdentifiers ordered by greedy nearest-neighbor traversal from `origin`.
///
/// - Parameters:
///   - stops: Snapshot pairs to order (id + resolved coordinate).
///   - origin: Trip start coordinate.
/// - Returns: Ordered array of PersistentIdentifiers.
func orderStops(
    _ stops: [(id: PersistentIdentifier, coordinate: CLLocationCoordinate2D)],
    from origin: CLLocationCoordinate2D
) -> [PersistentIdentifier] {
    var remaining = stops
    var ordered: [PersistentIdentifier] = []
    var current = origin

    while !remaining.isEmpty {
        // Find the nearest unvisited stop from the current position.
        guard let nearestIndex = remaining.indices.min(by: { a, b in
            haversineMeters(from: current, to: remaining[a].coordinate) <
            haversineMeters(from: current, to: remaining[b].coordinate)
        }) else { break }

        let nearest = remaining[nearestIndex]
        ordered.append(nearest.id)
        current = nearest.coordinate
        remaining.remove(at: nearestIndex)
    }

    return ordered
}
