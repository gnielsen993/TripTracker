//
//  MapClusterEngine.swift
//  TripTracker
//
//  Pure functions for grid-based geographic clustering of SavedPlaces into map bubbles.
//  No SwiftData dependency beyond the SavedPlace value (coordinate reads only).
//  All functions are file-level so @testable import TripTracker reaches them directly.
//
//  computeClusters: GREEN — implemented in 09-03.
//

import Foundation
import CoreLocation
import MapKit

// MARK: - PlaceCluster

/// A geographic cluster of SavedPlaces for display as a bubble on the map.
///
/// The center represents the computed centroid of all member places.
/// The boundingRegion spans all member coordinates plus a small padding margin.
/// Identifiable by a composite of center coordinates — stable for ForEach within a single
/// camera-change cycle (clusters are recomputed on onMapCameraChange(.onEnd)).
struct PlaceCluster: Sendable, Identifiable {
    /// Geographic centroid of all member places.
    let center: CLLocationCoordinate2D

    /// Number of SavedPlaces in this cluster.
    let count: Int

    /// MKCoordinateRegion that encompasses all member places.
    let boundingRegion: MKCoordinateRegion

    /// Stable identifier for ForEach: composite of centroid lat+lon rounded to 6 decimal places.
    var id: String {
        String(format: "%.6f,%.6f", center.latitude, center.longitude)
    }
}

// MARK: - computeClusters

/// Groups SavedPlaces into geographic clusters for map bubble display.
///
/// Uses a grid-based approach: the visible region is divided into a `gridSize × gridSize`
/// grid; places in the same cell form a cluster. The cluster's center is the mean
/// coordinate of its members; boundingRegion spans all members with a small margin.
///
/// Only places inside the region bounds and with count > 1 are returned — singletons
/// remain as individual Marker pins, not cluster bubbles.
///
/// GREEN — Plan 09-03.
///
/// - Parameters:
///   - places: The SavedPlaces to cluster (nil-coordinate excluded internally).
///   - region: The visible map region that defines the clustering grid bounds.
///   - gridSize: Number of grid cells along each axis (default 5, so 5×5 = 25 cells).
/// - Returns: Array of PlaceCluster values for cells with more than one place.
func computeClusters(
    _ places: [SavedPlace],
    in region: MKCoordinateRegion,
    gridSize: Int = 5
) -> [PlaceCluster] {
    guard gridSize > 0 else { return [] }

    let latSpan = region.span.latitudeDelta
    let lonSpan = region.span.longitudeDelta
    guard latSpan > 0, lonSpan > 0 else { return [] }

    let cellLat = latSpan / Double(gridSize)
    let cellLon = lonSpan / Double(gridSize)
    guard cellLat > 0, cellLon > 0 else { return [] }

    // Region bounding box
    let minLat = region.center.latitude - latSpan / 2
    let maxLat = region.center.latitude + latSpan / 2
    let minLon = region.center.longitude - lonSpan / 2
    let maxLon = region.center.longitude + lonSpan / 2

    // Cell key struct for dictionary grouping
    struct CellKey: Hashable {
        let row: Int
        let col: Int
    }

    // Accumulate coordinates per grid cell, including only places inside the region.
    var cellMembers: [CellKey: [CLLocationCoordinate2D]] = [:]

    for place in places {
        guard let coord = place.coordinate else { continue }
        let lat = coord.latitude
        let lon = coord.longitude
        // Include only places within the region bounding box
        guard lat >= minLat && lat <= maxLat else { continue }
        guard lon >= minLon && lon <= maxLon else { continue }

        // WR-03: clamp to [0, gridSize-1]. A place exactly on the maxLat/maxLon
        // boundary produces row/col == gridSize (an off-by-one ghost cell) without
        // this clamp, preventing it from clustering with its nearest neighbour in
        // the last real cell.
        let row = min(Int(floor((lat - minLat) / cellLat)), gridSize - 1)
        let col = min(Int(floor((lon - minLon) / cellLon)), gridSize - 1)
        let key = CellKey(row: row, col: col)
        cellMembers[key, default: []].append(coord)
    }

    // Build PlaceCluster for each cell with more than one member.
    // Singleton cells (count == 1) are intentionally excluded — they stay as Marker pins.
    var clusters: [PlaceCluster] = []

    for (_, members) in cellMembers {
        guard members.count > 1 else { continue }

        let cluster = clusterFromMembers(members)
        clusters.append(cluster)
    }

    return clusters
}

// MARK: - Private Helpers

/// Builds a PlaceCluster from a non-empty collection of member coordinates.
///
/// Computes the centroid (mean lat/lon) and a bounding region spanning all members,
/// with a minimum span floor of 0.02° so a nearly-collocated cluster is still zoomable.
private func clusterFromMembers(_ members: [CLLocationCoordinate2D]) -> PlaceCluster {
    // WR-02: callers guarantee count > 1 (computeClusters guard), but the function
    // signature does not encode that invariant. Guard defensively so a future refactor
    // or test passing an empty array returns a zero-count cluster instead of crashing
    // on the force-unwrapped min()/max() below.
    guard !members.isEmpty else {
        return PlaceCluster(center: .init(), count: 0, boundingRegion: .init())
    }
    let count = members.count

    // Centroid: mean latitude and longitude
    let avgLat = members.map(\.latitude).reduce(0, +) / Double(count)
    let avgLon = members.map(\.longitude).reduce(0, +) / Double(count)
    let center = CLLocationCoordinate2D(latitude: avgLat, longitude: avgLon)

    // Bounding box with a minimum span floor — safe because guard above ensures non-empty.
    let minLat = members.map(\.latitude).min()!
    let maxLat = members.map(\.latitude).max()!
    let minLon = members.map(\.longitude).min()!
    let maxLon = members.map(\.longitude).max()!

    let latDelta = max(maxLat - minLat, 0.02)
    let lonDelta = max(maxLon - minLon, 0.02)

    let boundingRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        ),
        span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
    )

    return PlaceCluster(center: center, count: count, boundingRegion: boundingRegion)
}
