//
//  ClusterEngine.swift
//  TripTracker
//
//  Pure functions for geographic clustering of SavedPlaces into multi-day trip segments.
//  No SwiftData dependency beyond the SavedPlace value (coordinate/locality/region reads).
//  All functions are file-level so @testable import TripTracker reaches them directly.
//
//  Algorithm: Seeded k-means-lite (D-10, D-11, D-12).
//    - k = numDays
//    - Centroids seeded from mustInclude coordinates, then farthest-point fill.
//    - Lloyd iteration capped at 20 for determinism (T-05-10).
//    - Nil coordinates excluded before clustering (T-05-13 / Pitfall 7).
//    - orderClusters: nearest-neighbor day sequence on cluster centroids.
//    - orderStopsInCluster: greedy nearest-neighbor within each day.
//    - dayLabel: dominant locality → first region → "Day N" (D-12).
//
//  D-16: Fully on-device, deterministic, no live AI calls.
//

import Foundation
import CoreLocation

// MARK: - Public Entry Point

/// Clusters `places` into exactly `numDays` ordered groups.
///
/// Each returned inner array is an ordered list of places for one day, sequenced
/// to minimise cross-day driving. Within each day stops are greedy nearest-neighbour
/// ordered. Must-include places are anchored to their nearest cluster centroid (D-11).
///
/// Guards: returns `[]` if `numDays <= 0` or `places` is empty.
/// Nil-coordinate places are silently excluded before clustering (Pitfall 7 / T-05-13).
///
/// - Parameters:
///   - places: All candidate places (nil-coordinate excluded internally).
///   - numDays: Number of day clusters (`k`). Must be >= 1.
///   - mustInclude: Places used to seed initial centroids; each lands in its nearest cluster (D-11).
/// - Returns: Array of `numDays` arrays, each ordered for a single day.
func clusterPlaces(
    _ places: [SavedPlace],
    intoDayCount numDays: Int,
    mustInclude: [SavedPlace]
) -> [[SavedPlace]] {
    guard numDays > 0, !places.isEmpty else { return [] }

    // Exclude nil-coordinate places (Pitfall 7 / T-05-13).
    let validPlaces = places.filter { $0.coordinate != nil }
    guard !validPlaces.isEmpty else { return Array(repeating: [], count: numDays) }

    // If fewer valid places than days, distribute 1-per-day, rest empty.
    let effectiveK = min(numDays, validPlaces.count)

    // Step 1: Seed centroids.
    let validMustInclude = mustInclude.filter { $0.coordinate != nil }
    var centroids = seedCentroids(mustInclude: validMustInclude, allPlaces: validPlaces, k: effectiveK)

    // Step 2: Lloyd's algorithm — max 20 iterations (T-05-10).
    var clusters = [[SavedPlace]](repeating: [], count: effectiveK)
    for _ in 0..<20 {
        let newClusters = assignToCentroids(validPlaces, centroids: centroids)
        let newCentroids = zip(newClusters, centroids).map { cluster, fallback in
            centroid(of: cluster) ?? fallback
        }
        let converged = zip(newCentroids, centroids).allSatisfy { a, b in
            abs(a.latitude - b.latitude) < 1e-9 && abs(a.longitude - b.longitude) < 1e-9
        }
        clusters = newClusters
        centroids = newCentroids
        if converged { break }
    }

    // Step 3: Order clusters as a nearest-neighbour day sequence.
    let orderedPairs = orderClusters(clusters, centroids: centroids)

    // Step 4: Within each day, order stops greedy nearest-neighbour.
    var result: [[SavedPlace]] = orderedPairs.map { (cluster, clusterCentroid) in
        clusterOrderStops(cluster, from: clusterCentroid)
    }

    // Pad with empty arrays if effectiveK < numDays.
    while result.count < numDays {
        result.append([])
    }

    return result
}

// MARK: - Centroid Seeding

/// Seeds initial centroids for k-means from must-include places, then fills remaining
/// slots with farthest-point initialisation to maximise initial spread.
///
/// - Parameters:
///   - mustInclude: Places whose coordinates become the first centroid seeds.
///     Capped to `k` seeds (D-11 — the first k must-includes become initial centroids).
///   - allPlaces: Full candidate set; used for farthest-point fill.
///   - k: Target number of centroids (= numDays).
/// - Returns: Array of exactly `k` (or fewer if `allPlaces` exhausted) seed coordinates.
func seedCentroids(
    mustInclude: [SavedPlace],
    allPlaces: [SavedPlace],
    k: Int
) -> [CLLocationCoordinate2D] {
    var seeds: [CLLocationCoordinate2D] = mustInclude
        .compactMap { $0.coordinate }
        .prefix(k)
        .map { $0 }

    // Farthest-point fill: pick the candidate coordinate maximally far from all current seeds.
    let allCoords = allPlaces.compactMap { $0.coordinate }
    while seeds.count < k {
        let farthest = allCoords.max { a, b in
            // Distance from `a` to its nearest existing seed vs `b` to its nearest seed.
            let minDistA = seeds.compactMap { haversineMeters(from: a, to: $0) }.min() ?? 0
            let minDistB = seeds.compactMap { haversineMeters(from: b, to: $0) }.min() ?? 0
            return minDistA < minDistB
        }
        guard let f = farthest, !seeds.contains(where: { $0.latitude == f.latitude && $0.longitude == f.longitude }) else {
            // All candidate coordinates exhausted (fewer distinct coords than k).
            break
        }
        seeds.append(f)
    }
    return seeds
}

// MARK: - Day Auto-Labels (D-12)

/// Derives an auto-label for a day cluster.
///
/// Priority: dominant locality → first non-empty region → "Day N".
/// The label is editable by the user in DaySection; this provides a sensible default.
///
/// - Parameters:
///   - cluster: Places in the day's cluster.
///   - dayNumber: 1-based day number shown in the label.
/// - Returns: Display string, e.g. "Day 2 — Moab area".
func dayLabel(for cluster: [SavedPlace], dayNumber: Int) -> String {
    let localities = cluster.compactMap { $0.locality }.filter { !$0.isEmpty }
    if !localities.isEmpty {
        let dominant = localities
            .reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
            .max(by: { $0.value < $1.value })?.key
        if let loc = dominant {
            return "Day \(dayNumber) — \(loc)"
        }
    }
    let regions = cluster.compactMap { $0.region }.filter { !$0.isEmpty }
    if let region = regions.first {
        return "Day \(dayNumber) — \(region)"
    }
    return "Day \(dayNumber)"
}

// MARK: - Stop Ordering Within a Cluster

/// Orders a cluster's stops via greedy nearest-neighbour from the cluster centroid.
///
/// - Parameters:
///   - places: Places to order (all must have non-nil coordinates).
///   - origin: Starting coordinate (cluster centroid).
/// - Returns: Places ordered to minimise within-day driving.
func orderStops(_ places: [SavedPlace], from origin: CLLocationCoordinate2D) -> [SavedPlace] {
    clusterOrderStops(places, from: origin)
}

// MARK: - Private Helpers

/// Assigns each place to the nearest centroid, returning `k` clusters.
private func assignToCentroids(
    _ places: [SavedPlace],
    centroids: [CLLocationCoordinate2D]
) -> [[SavedPlace]] {
    var clusters = [[SavedPlace]](repeating: [], count: centroids.count)
    for place in places {
        guard let coord = place.coordinate else { continue }
        let nearest = centroids.enumerated().min { a, b in
            haversineMeters(from: coord, to: a.element) < haversineMeters(from: coord, to: b.element)
        }?.offset ?? 0
        clusters[nearest].append(place)
    }
    return clusters
}

/// Computes the geographic centroid (mean lat/lon) of a cluster.
/// Returns nil if the cluster is empty.
private func centroid(of places: [SavedPlace]) -> CLLocationCoordinate2D? {
    let coords = places.compactMap { $0.coordinate }
    guard !coords.isEmpty else { return nil }
    let avgLat = coords.map { $0.latitude }.reduce(0, +) / Double(coords.count)
    let avgLon = coords.map { $0.longitude }.reduce(0, +) / Double(coords.count)
    return CLLocationCoordinate2D(latitude: avgLat, longitude: avgLon)
}

/// Orders clusters as a nearest-neighbour sequence of days based on cluster centroids,
/// starting from the cluster closest to the overall geographic centre of all places.
///
/// Returns `[(cluster, centroid)]` pairs so callers can use the centroid as the
/// within-day stop-ordering origin.
private func orderClusters(
    _ clusters: [[SavedPlace]],
    centroids: [CLLocationCoordinate2D]
) -> [(cluster: [SavedPlace], centroid: CLLocationCoordinate2D)] {
    guard !clusters.isEmpty else { return [] }

    // Filter to non-empty clusters.
    let pairs = zip(clusters, centroids)
        .filter { !$0.0.isEmpty }
        .map { (cluster: $0.0, centroid: $0.1) }

    guard !pairs.isEmpty else {
        // All clusters empty — return empty pairs for each centroid.
        return zip(clusters, centroids).map { (cluster: $0.0, centroid: $0.1) }
    }

    // Geographic centre of all cluster centroids.
    let allCentroids = pairs.map { $0.centroid }
    let avgLat = allCentroids.map { $0.latitude }.reduce(0, +) / Double(allCentroids.count)
    let avgLon = allCentroids.map { $0.longitude }.reduce(0, +) / Double(allCentroids.count)
    let geoCenter = CLLocationCoordinate2D(latitude: avgLat, longitude: avgLon)

    // Nearest-neighbour traversal of cluster centroids.
    var remaining = pairs
    var ordered: [(cluster: [SavedPlace], centroid: CLLocationCoordinate2D)] = []
    var current = geoCenter

    while !remaining.isEmpty {
        guard let nearestIdx = remaining.indices.min(by: { a, b in
            haversineMeters(from: current, to: remaining[a].centroid) <
            haversineMeters(from: current, to: remaining[b].centroid)
        }) else { break }
        ordered.append(remaining[nearestIdx])
        current = remaining[nearestIdx].centroid
        remaining.remove(at: nearestIdx)
    }

    return ordered
}

/// Greedy nearest-neighbour ordering of places within a single day cluster.
private func clusterOrderStops(_ places: [SavedPlace], from origin: CLLocationCoordinate2D) -> [SavedPlace] {
    var remaining = places
    var ordered: [SavedPlace] = []
    var current = origin
    while !remaining.isEmpty {
        guard let nearest = remaining.min(by: { a, b in
            haversineMeters(from: current, to: a.coordinate ?? origin) <
            haversineMeters(from: current, to: b.coordinate ?? origin)
        }) else { break }
        ordered.append(nearest)
        current = nearest.coordinate ?? current
        remaining.removeAll { $0.id == nearest.id }
    }
    return ordered
}
