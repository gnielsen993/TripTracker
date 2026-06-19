//
//  RouteMapView.swift
//  TripTracker
//
//  Reusable route map showing a MapPolyline route and Marker pins for each stop.
//  Used as a 160pt card embed in ItineraryDraftView and as a full-bleed detail map.
//
//  MAP-08 / D-16: Marker only — never Annotation.
//  Theme: all colors via theme tokens — no hex or hardcoded Color values.
//  Accessibility: container marked hidden with a descriptive label for VoiceOver.
//

import SwiftUI
import MapKit
import CoreLocation

struct RouteMapView: View {
    /// Ordered coordinates for each stop in the itinerary (origin first).
    let orderedCoordinates: [CLLocationCoordinate2D]
    /// Stop names for accessibility and Marker labels.
    let stopNames: [String]
    /// When true the map fills all safe area edges (full-bleed detail mode).
    /// When false the caller constrains the frame (e.g. 160pt card).
    var fullBleed: Bool = false

    @Environment(\.theme) private var theme

    var body: some View {
        Map {
            // Polyline connecting ordered stops.
            if orderedCoordinates.count >= 2 {
                MapPolyline(coordinates: orderedCoordinates)
                    .stroke(theme.colors.accent, lineWidth: 3)
            }

            // Marker per stop — origin (first) uses accent tint, remaining use textSecondary.
            // Marker only — never Annotation (MAP-08 / D-16).
            ForEach(Array(orderedCoordinates.enumerated()), id: \.offset) { index, coord in
                Marker(
                    stopNames.indices.contains(index) ? stopNames[index] : "Stop \(index + 1)",
                    coordinate: coord
                )
                .tint(index == 0 ? theme.colors.accent : theme.colors.textSecondary)
            }
        }
        .mapControlVisibility(.hidden)
        .disabled(true)
        .if(fullBleed) { $0.ignoresSafeArea(.all) }
        .accessibilityHidden(true)
        .accessibilityLabel("Route map showing \(orderedCoordinates.count) stop\(orderedCoordinates.count == 1 ? "" : "s")")
    }
}

// MARK: - Conditional modifier helper

private extension View {
    @ViewBuilder
    func `if`<Transform: View>(_ condition: Bool, transform: (Self) -> Transform) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}
