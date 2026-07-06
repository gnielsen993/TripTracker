//
//  MapClusterEngine.swift
//  TripTracker
//
//  Pure functions for grid-based geographic clustering of SavedPlaces into map bubbles.
//  No SwiftData dependency beyond the SavedPlace value (coordinate reads only).
//  All functions are file-level so @testable import TripTracker reaches them directly.
//
//  computeClusters: RED stub — implemented in 09-03.
//

import Foundation
import CoreLocation
import MapKit

// MARK: - PlaceCluster

/// A geographic cluster of SavedPlaces for display as a bubble on the map.
///
/// The center represents the computed centroid of all member places.
/// The boundingRegion spans all member coordinates plus a small padding margin.
struct PlaceCluster: Sendable {
    /// Geographic centroid of all member places.
    let center: CLLocationCoordinate2D

    /// Number of SavedPlaces in this cluster.
    let count: Int

    /// MKCoordinateRegion that encompasses all member places.
    let boundingRegion: MKCoordinateRegion
}

// MARK: - computeClusters

/// Groups SavedPlaces into geographic clusters for map bubble display.
///
/// Uses a grid-based approach: the visible region is divided into a `gridSize × gridSize`
/// grid; places in the same cell form a cluster. The cluster's center is the mean
/// coordinate of its members; boundingRegion spans all members with a small margin.
///
/// Nil-coordinate places are excluded before clustering.
///
/// RED stub — returns [] until Plan 09-03 implements the real algorithm.
///
/// - Parameters:
///   - places: The SavedPlaces to cluster (nil-coordinate excluded internally).
///   - region: The visible map region that defines the clustering grid bounds.
///   - gridSize: Number of grid cells along each axis (default 5, so 5×5 = 25 cells).
/// - Returns: Array of PlaceCluster values, or [] in this RED stub.
func computeClusters(
    _ places: [SavedPlace],
    in region: MKCoordinateRegion,
    gridSize: Int = 5
) -> [PlaceCluster] {
    // RED stub — implemented in 09-03
    return []
}
