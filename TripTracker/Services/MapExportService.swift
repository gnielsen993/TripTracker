//
//  MapExportService.swift
//  TripTracker
//
//  Pure static functions for exporting trip routes to Apple Maps and Google Maps.
//  No network calls — URL construction only. Testable via @testable import TripTracker.
//
//  D-08: Export to both Apple Maps and Google Maps via URL schemes. No SDKs or API keys.
//  D-09: Adaptive format — multi-waypoint driving route for small stop counts.
//  T-05-01: All URL construction via URLComponents + URLQueryItem (never string concatenation).
//

import Foundation
import CoreLocation
import MapKit

/// Static utility for exporting trip routes to Apple Maps and Google Maps.
/// All URL construction methods are pure and synchronous — use them in unit tests directly.
struct MapExportService {

    // MARK: - Apple Maps

    /// Creates an array of `MKMapItem` from coordinates for use with `MKMapItem.openMaps`.
    /// Uses iOS 26 API: `MKMapItem(location:address:)` — `MKPlacemark(coordinate:)` is deprecated iOS 26.
    static func appleMapItems(from coordinates: [CLLocationCoordinate2D]) -> [MKMapItem] {
        coordinates.map { coordinate in
            MKMapItem(
                location: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude),
                address: nil
            )
        }
    }

    /// Opens Apple Maps with a multi-stop driving route.
    /// System call — not unit-tested; use `appleMapItems(from:)` for testable URL data.
    static func openAppleMaps(stops: [CLLocationCoordinate2D]) {
        let items = appleMapItems(from: stops)
        let launchOptions: [String: Any] = [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault
        ]
        MKMapItem.openMaps(with: items, launchOptions: launchOptions)
    }

    // MARK: - Google Maps

    /// Constructs a Google Maps web URL for a multi-stop driving route.
    ///
    /// Returns `nil` when fewer than 2 stops are provided (no route possible).
    /// Uses waypoints pipe-join syntax for intermediate stops (D-09).
    /// URL is built via URLComponents + URLQueryItem — never string concatenation (T-05-01).
    ///
    /// - Parameter stops: Ordered stop coordinates. Requires at least 2.
    /// - Returns: A fully-encoded Google Maps directions URL, or `nil` if stop count < 2.
    static func googleMapsURL(stops: [CLLocationCoordinate2D]) -> URL? {
        guard stops.count >= 2 else { return nil }

        let origin = stops.first!
        let destination = stops.last!

        // Intermediate waypoints (all stops between first and last)
        let waypoints = stops.dropFirst().dropLast()

        var components = URLComponents(string: "https://www.google.com/maps/dir/")!
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "origin", value: "\(origin.latitude),\(origin.longitude)"),
            URLQueryItem(name: "destination", value: "\(destination.latitude),\(destination.longitude)"),
            URLQueryItem(name: "travelmode", value: "driving")
        ]

        if !waypoints.isEmpty {
            // Google Maps expects intermediate waypoints pipe-delimited: "lat,lon|lat,lon"
            let waypointString = waypoints
                .map { "\($0.latitude),\($0.longitude)" }
                .joined(separator: "|")
            queryItems.append(URLQueryItem(name: "waypoints", value: waypointString))
        }

        components.queryItems = queryItems
        return components.url
    }
}
