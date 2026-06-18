//
//  SavedPlace+Coordinate.swift
//  TripTracker
//
//  Convenience accessor returning a CLLocationCoordinate2D from optional lat/lon fields.
//  Not a stored property — no schema change; pure computed extension.
//

import CoreLocation

extension SavedPlace {
    /// Returns a CLLocationCoordinate2D if both latitude and longitude are non-nil.
    /// Returns nil for places with incomplete coordinate data (e.g., manual saves without geocoding).
    var coordinate: CLLocationCoordinate2D? {
        guard let lat = latitude, let lon = longitude else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}
