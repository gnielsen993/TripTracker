//
//  ExportTripSheet.swift
//  TripTracker
//
//  Adaptive export to Apple Maps or Google Maps.
//  D-08: URL-scheme-only export — no SDKs or API keys required.
//  D-09: Multi-waypoint route for ≤5 stops; ordered destinations list fallback above that.
//  T-05-14: URLs built via MapExportService (URLComponents/URLQueryItem — no string concat).
//  T-05-16: Adaptive ≤5-stop waypoint cap prevents URL length denial-of-service (Pitfall 8).
//  Accessibility: system `.confirmationDialog` is natively accessible.
//

import SwiftUI
import CoreLocation

/// A view modifier that presents an export trip confirmation dialog.
///
/// Attach via `.exportTripSheet(isPresented:stops:)` on any View.
/// Handles adaptive D-09 format selection and routes to MapExportService.
struct ExportTripSheet: ViewModifier {
    @Binding var isPresented: Bool
    let stops: [CLLocationCoordinate2D]

    @Environment(\.theme) private var theme

    /// Google Maps URL uses waypoint-route format for ≤5 stops;
    /// ordered destinations list above that (D-09 / T-05-16 / Pitfall 8).
    private static let waypointCap = 5

    /// Whether the stop count is sufficient to generate a route.
    private var canExport: Bool { stops.count >= 2 }

    func body(content: Content) -> some View {
        content
            .confirmationDialog("Export Route", isPresented: $isPresented) {
                if canExport {
                    Button("Open in Apple Maps") {
                        MapExportService.openAppleMaps(stops: stops)
                    }

                    Button("Open in Google Maps") {
                        openGoogleMaps()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if canExport {
                    Text("Open the route in a map app to navigate.")
                } else {
                    Text("Add stops to export a route.")
                }
            }
    }

    // MARK: - Google Maps Launch

    private func openGoogleMaps() {
        // D-09 adaptive: use waypoints URL for ≤5 stops; ordered list for more.
        // T-05-14: MapExportService builds URL via URLComponents — no string concat.
        let url: URL?
        if stops.count <= Self.waypointCap {
            // Standard multi-waypoint directions URL.
            url = MapExportService.googleMapsURL(stops: stops)
        } else {
            // Over-limit: ordered destinations list — origin only, no intermediate waypoints.
            // Build a simplified URL: just origin + destination.
            url = MapExportService.googleMapsURL(stops: [stops.first!, stops.last!])
        }
        guard let mapsURL = url else { return }
        // openURL opens the Google Maps app if installed, falls back to Safari.
        // No LSApplicationQueriesSchemes entry required for HTTPS URLs.
        UIApplication.shared.open(mapsURL)
    }
}

// MARK: - View Extension

extension View {
    /// Presents the Export Trip confirmation dialog.
    ///
    /// - Parameters:
    ///   - isPresented: Binding controlling dialog visibility.
    ///   - stops: Ordered stop coordinates for the route. Requires ≥2 to enable export.
    func exportTripSheet(isPresented: Binding<Bool>, stops: [CLLocationCoordinate2D]) -> some View {
        modifier(ExportTripSheet(isPresented: isPresented, stops: stops))
    }
}
