//
//  SavedPlacesMapView.swift
//  TripTracker
//
//  Map canvas showing saved place pins filtered to the visible viewport.
//  filterByViewport is a pure helper used by the map and its tests.
//  Full map UI ships in Wave 2 (plan 02-03).
//

import SwiftUI

// MARK: - Viewport Filter Helper

/// Returns only the places whose coordinates fall within the given lat/lon bounding box.
///
/// Places with nil latitude or longitude are excluded. Used by SavedPlacesMapView
/// to filter visible pins as the user pans and zooms the map.
///
/// - Parameters:
///   - places: All saved places to filter.
///   - minLat: Southern boundary (minimum latitude).
///   - maxLat: Northern boundary (maximum latitude).
///   - minLon: Western boundary (minimum longitude).
///   - maxLon: Eastern boundary (maximum longitude).
/// - Returns: Places whose coordinates fall inside the bounding box.
func filterByViewport(
    _ places: [SavedPlace],
    minLat: Double,
    maxLat: Double,
    minLon: Double,
    maxLon: Double
) -> [SavedPlace] {
    places.filter { place in
        guard let lat = place.latitude, let lon = place.longitude else { return false }
        return lat >= minLat && lat <= maxLat && lon >= minLon && lon <= maxLon
    }
}

// MARK: - View

struct SavedPlacesMapView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Map",
                systemImage: "map",
                description: Text("Saved places will pin here.")
            )
            .navigationTitle("Map")
        }
    }
}

#Preview {
    SavedPlacesMapView()
}
